# Створення VPC та Amazon EKS через Terraform

**Домашнє завдання №2 (Тема 5. Kubernetes)**

[Звіт про перевірку](report.md)

Проєкт автоматизує розгортання мережевої інфраструктури VPC та керованого кластера Amazon EKS у регіоні `eu-north-1` двома окремими Terraform-конфігураціями (`vpc/` і `eks/`), зв’язаними через `terraform_remote_state` у спільному S3 backend. Кластер розгортає дві managed node group-и — `cpu-nodes` та `gpu-nodes` — для демонстрації ізоляції робочих навантажень.

## 1. Структура проєкту

```text
eks-vpc-cluster/
├── vpc/
│   ├── main.tf              # офіційний модуль terraform-aws-modules/vpc/aws (~> 5.0)
│   ├── variables.tf         # регіон, CIDR, AZ, підмережі, параметри NAT
│   ├── outputs.tf           # vpc_id, public_subnets, private_subnets, vpc_cidr_block, azs, nat_public_ips
│   ├── terraform.tf         # версії Terraform/AWS provider і default_tags
│   ├── backend.tf           # S3 backend (vpc/terraform.tfstate) із нативним lockfile
│   └── .terraform.lock.hcl  # зафіксована версія провайдера hashicorp/aws
├── eks/
│   ├── main.tf              # офіційний модуль terraform-aws-modules/eks/aws (~> 20.0)
│   ├── variables.tf         # параметри кластера, remote state, cpu-nodes і gpu-nodes
│   ├── outputs.tf           # cluster_name, cluster_arn, cluster_endpoint, cluster_version, vpc_id, region, configure_kubectl
│   ├── terraform.tf         # версії Terraform/AWS provider і default_tags
│   ├── backend.tf           # S3 backend (eks/terraform.tfstate) із нативним lockfile
│   ├── data.tf              # data "terraform_remote_state" "vpc"
│   └── .terraform.lock.hcl  # зафіксовані версії провайдерів
├── scripts/
│   └── check_env.sh         # read-only перевірка terraform, aws, kubectl і форматування HCL
├── screenshots/             # скриншоти практичної перевірки для report.md
├── .gitattributes
├── README.md
└── report.md
```

Кореневий `main.tf` навмисно відсутній: `vpc/` і `eks/` запускаються окремо, а передача `vpc_id` та `private_subnets` у `eks/` відбувається виключно через `data "terraform_remote_state" "vpc"`.

## 2. Архітектура та рішення під AWS Free Tier / Free Plan

- **Регіон і мережа (`eu-north-1`):** VPC `10.0.0.0/16` у двох зонах доступності (`eu-north-1a`, `eu-north-1b`), public-підмережі `10.0.1.0/24`, `10.0.3.0/24`, private-підмережі `10.0.2.0/24`, `10.0.4.0/24`.
- **NAT Gateway і приватні підмережі:** увімкнено один спільний NAT Gateway (`single_nat_gateway = true`), що вдвічі зменшує витрати порівняно з окремим NAT на кожну AZ. Вузли EKS розміщені у `private_subnets` (production-like підхід: вузли не мають прямого публічного доступу з інтернету, не витрачають окремі публічні IPv4 та реально використовують створений NAT Gateway).
- **Версія Kubernetes (`1.35`):** обрано версію в режимі **Standard Support** із `cluster_upgrade_policy.support_type = "STANDARD"`, щоб уникнути підвищеного тарифу Extended Support (0,60 USD/год). Перед запуском у хмарі варто перевірити актуальний список версій командою `aws eks describe-cluster-versions --region eu-north-1 --status STANDARD_SUPPORT`.
- **Поділ на `cpu-nodes` і `gpu-nodes`:**
  - `cpu-nodes`: `t3.small` (2 vCPU, 2 ГБ RAM, до 11 pods на вузол), `min=1 / desired=1 / max=2`, мітка `workload=cpu`. Обрано `t3.small` замість `t3.micro`, оскільки `t3.micro` (1 ГБ RAM, максимум 4 pods) недостатньо стабільний для системних подів EKS і CoreDNS; водночас `t3.small` дозволений на AWS Free Plan (для акаунтів після 15.07.2025).
  - `gpu-nodes`: на AWS Free Tier / Free Plan реальні GPU-інстанси (`g4dn`, `p3`) недоступні, не входять у перелік дозволених інстансів Free Plan, мають нульову квоту G/VT vCPU за замовчуванням у нових акаунтах і коштують суттєво дорожче навіть за короткий тест. Тому друга node group свідомо реалізована як **симуляція GPU/workload-ізоляції** на `t3.small` (`min=1 / desired=1 / max=2`) із мітками `workload=gpu`, `accelerator=simulated-gpu` та taint `workload=gpu:NoSchedule`. З погляду Kubernetes-планувальника це повністю відтворює архітектурний поділ навантажень: системні й звичайні поди (включно з `coredns`) плануються лише на `cpu-nodes`, тоді як GPU-навантаження потребують відповідних `nodeSelector` і `tolerations`. Для переходу на реальні GPU у продакшені достатньо змінити два параметри — `gpu_node_instance_types = ["g4dn.xlarge"]` та `ami_type = "AL2023_x86_64_NVIDIA"`.
- **Примітка щодо витрат:** Amazon EKS Control Plane (0,10 USD/год) і NAT Gateway (~0,045 USD/год) не входять до Always Free, але покриваються стартовими кредитами AWS Free Plan. Після перевірки ресурси потрібно одразу видалити командами з розділу 7.

## 3. Передумови та локальна перевірка (без AWS)

Потрібні Terraform `>= 1.10.0, < 2.0.0`, AWS CLI v2, `kubectl` та налаштовані облікові дані AWS (профіль за замовчуванням або через змінну середовища `AWS_PROFILE`).

Перевірка інструментів і форматування без змін системи та без викликів AWS:

```bash
cd eks-vpc-cluster
bash scripts/check_env.sh
```

Статична валідація модулів локально (без доступу до S3 backend):

```bash
terraform -chdir=vpc init -backend=false
terraform -chdir=vpc validate
terraform -chdir=eks init -backend=false
terraform -chdir=eks validate
```

Перевірка активного AWS-профілю перед роботою у хмарі:

```bash
# Якщо використовується окремий профіль (наприклад, goit-terraform):
# export AWS_PROFILE=goit-terraform
aws sts get-caller-identity
```

Якщо автентифікація виконана через браузерну сесію `aws login --region eu-north-1`, провайдер `hashicorp/aws v5.x` не читає `login_session` напряму з `~/.aws/config`. У PowerShell перед запуском Terraform експортуйте свіжий тимчасовий STS-токен у поточну сесію (спочатку очистивши старі змінні `Env:AWS_*`):

```powershell
Remove-Item Env:AWS_ACCESS_KEY_ID, Env:AWS_SECRET_ACCESS_KEY, Env:AWS_SESSION_TOKEN, Env:AWS_CREDENTIAL_EXPIRATION -ErrorAction SilentlyContinue
aws configure export-credentials --format powershell | Invoke-Expression
```

> Примітка: тимчасовий токен `aws login` діє 15 хвилин. Якщо під час довгого `terraform apply` для `eks/` токен завершиться до розблокування S3 lockfile, перевірте відсутність активного процесу `terraform` та сирітських node group-ів, оновіть токен, зніміть завислий lock командою `terraform force-unlock <LOCK_ID>` і повторіть `terraform apply`. Детальний розбір такого кейсу наведено в [report.md](report.md).

## 4. Одноразова підготовка S3 bucket для Terraform state

Обидві конфігурації зберігають state у S3 bucket `mlops-tfstate-econolic` у регіоні `eu-north-1` (`vpc/terraform.tfstate` та `eks/terraform.tfstate`) із нативним S3-блокуванням (`use_lockfile = true`). Якщо бакет ще не створено, виконайте один раз:

```bash
aws s3api create-bucket \
  --bucket mlops-tfstate-econolic \
  --region eu-north-1 \
  --create-bucket-configuration LocationConstraint=eu-north-1

aws s3api put-public-access-block \
  --bucket mlops-tfstate-econolic \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

aws s3api put-bucket-versioning \
  --bucket mlops-tfstate-econolic \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption \
  --bucket mlops-tfstate-econolic \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
```

Якщо використовуєте інше ім’я бакета, оновіть `bucket` у `vpc/backend.tf`, `eks/backend.tf` і значення `state_bucket` у `eks/variables.tf` (або передайте через `-backend-config` та `-var="state_bucket=..."`).

## 5. Створення інфраструктури (`vpc/` → `eks/`)

### Крок 1. Створення VPC

```bash
cd vpc
terraform init -reconfigure
terraform plan
terraform apply
terraform output
```

Переконайтеся, що `terraform output` повернув `vpc_id`, `public_subnets` і `private_subnets`.

### Крок 2. Створення EKS-кластера

```bash
cd ../eks
terraform init -reconfigure
terraform plan
terraform apply
terraform output
```

Створення EKS-кластера та обох node group-ів зазвичай триває 10–15 хвилин.

## 6. Підключення та перевірка через `kubectl`

```bash
aws eks --region eu-north-1 update-kubeconfig --name goit-mlops-eks
kubectl config current-context
kubectl get nodes -o wide --show-labels
kubectl get pods -A
```

Перевірка ізоляції `cpu-nodes` і `gpu-nodes` (мітки та taint — працює однаково в Bash і PowerShell):

```bash
kubectl get nodes -o wide -L workload,accelerator
kubectl get nodes -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints
```

Очікуваний результат: обидва worker-вузли (по одному з `cpu-nodes` та `gpu-nodes`) мають статус `Ready`, `cpu-nodes` має мітку `workload=cpu` без taint, а `gpu-nodes` — мітки `workload=gpu`, `accelerator=simulated-gpu` і taint `workload=gpu:NoSchedule`.

## 7. Видалення ресурсів (`eks/` → `vpc/`)

Порядок видалення критично важливий: EKS залежить від підмереж і VPC, тому спершу видаляється кластер.

### Крок 1. Видалення EKS

```bash
cd eks
terraform destroy
```

### Крок 2. Видалення VPC

```bash
cd ../vpc
terraform destroy
```

### Крок 3. Контрольна перевірка відсутності залишкових платних ресурсів

```bash
aws eks list-clusters --region eu-north-1
aws ec2 describe-instances --region eu-north-1 --filters "Name=instance-state-name,Values=pending,running,stopping,stopped" --query "Reservations[].Instances[].InstanceId"
aws ec2 describe-nat-gateways --region eu-north-1 --filter "Name=state,Values=pending,available" --query "NatGateways[].NatGatewayId"
aws ec2 describe-addresses --region eu-north-1 --query "Addresses[].AllocationId"
aws ec2 describe-volumes --region eu-north-1 --query "Volumes[].VolumeId"
```

Усі списки повинні бути порожніми (`[]`). За потреби після завершення курсу можна також очистити й видалити S3 state bucket (усі версії об’єктів і delete markers, потім `aws s3api delete-bucket`).
