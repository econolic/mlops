# Звіт про розгортання та перевірку VPC і Amazon EKS через Terraform

Інфраструктура VPC та кластера Amazon EKS `goit-mlops-eks` (Kubernetes `1.35`) повністю розгорнута в регіоні `eu-north-1` двома ізольованими Terraform-конфігураціями (`vpc/` → `eks/`), зв’язаними через `data "terraform_remote_state" "vpc"` у S3 backend `mlops-tfstate-econolic`. Підключення через `aws eks update-kubeconfig` і `kubectl` підтвердило статус `Ready` для обох node group-ів (`cpu-nodes` і `gpu-nodes`) та роботу всіх 8 системних подів без рестартів. Після збору доказів усі 67 керованих ресурсів (`48` в `eks/` + `19` в `vpc/`) успішно видалено у зворотному порядку, а контрольний аудит AWS CLI та консолі підтвердив нульовий залишок платних ресурсів.

## 1. Конфігурація стенда та обґрунтування рішень

| Параметр | Фактичне значення |
|---|---|
| Регіон і AZ | `eu-north-1` (`eu-north-1a`, `eu-north-1b`) |
| Terraform CLI | `1.17.3` (`required_version = ">= 1.10.0, < 2.0.0"`) |
| AWS Provider | `hashicorp/aws 5.100.0` (`>= 5.0, < 6.0`) |
| Модуль VPC | `terraform-aws-modules/vpc/aws 5.21.0` |
| Модуль EKS | `terraform-aws-modules/eks/aws 20.37.2` |
| S3 Remote State | `s3://mlops-tfstate-econolic` (`vpc/terraform.tfstate`, `eks/terraform.tfstate`, `encrypt = true`, `use_lockfile = true`) |
| Версія Kubernetes | `1.35` (`v1.35.11-eks-609cc31`, `support_type = "STANDARD"`) |
| Мережа VPC | `10.0.0.0/16`, public (`10.0.1.0/24`, `10.0.3.0/24`), private (`10.0.2.0/24`, `10.0.4.0/24`), 1 NAT Gateway |
| Node groups | `cpu-nodes` (`t3.small`, `1–2`, `workload=cpu`) та `gpu-nodes` (`t3.small`, `1–2`, `workload=gpu`, `accelerator=simulated-gpu`, taint `workload=gpu:NoSchedule`) |

### Чому для `gpu-nodes` обрано симуляцію workload-ізоляції

1. **Обмеження AWS Free Plan і квот:** на акаунті Free Plan реальні GPU-інстанси (`g4dn`, `p3`) не входять у дозволений перелік інстансів і за замовчуванням мають квоту `0 vCPU` для сімейств G/VT.
2. **Контроль витрат:** навіть за наявності квоти GPU-інстанси значно швидше витрачають стартові кредити, тоді як мета лабораторної роботи — відпрацювати архітектуру IaC, `terraform_remote_state` і поділ робочих навантажень у Kubernetes.
3. **Повна архітектурна еквівалентність у Kubernetes:** виділена managed node group `gpu-nodes` на `t3.small` має окремі мітки (`workload=gpu`, `accelerator=simulated-gpu`) і taint `workload=gpu:NoSchedule`. Завдяки цьому системні поди (`coredns`) і звичайні CPU-сервіси автоматично плануються лише на `cpu-nodes`, а для запуску на `gpu-nodes` потрібні явні `nodeSelector` та `tolerations`. Для переходу на реальний GPU у продакшені достатньо змінити два параметри (`gpu_node_instance_types = ["g4dn.xlarge"]` та `ami_type = "AL2023_x86_64_NVIDIA"`).
4. **Чому `t3.small`, а не `t3.micro`:** `t3.small` (2 vCPU, 2 ГБ RAM, до 11 pods) входить до дозволених інстансів Free Plan і стабільно витримує системні поди EKS (`aws-node`, `kube-proxy`, `eks-pod-identity-agent`, `coredns`), тоді як `t3.micro` (1 ГБ RAM, максимум 4 pods) на EKS схильний до нестачі пам’яті та проблем із плануванням подів.

## 2. Локальна перевірка та підготовка S3 remote state

Перед роботою в AWS виконано локальну статичну перевірку:
- `bash scripts/check_env.sh` — **PASS** (`Terraform v1.17.3`, `aws-cli/2.39.3`, `kubectl v1.36.1`, `terraform fmt -check -recursive` без зауважень).
- `vpc/`: `terraform init -backend=false` та `terraform validate` — **PASS** (`Success! The configuration is valid.`).
- `eks/`: `terraform init -backend=false` та `terraform validate` — **PASS** (`Success! The configuration is valid.`).

У `eu-north-1` створено S3 bucket `mlops-tfstate-econolic` із увімкненим **Block Public Access** (усі 4 прапорці `true`), **Bucket Versioning = Enabled** і шифруванням **SSE-S3 (AES256)**.

![Властивості S3 state bucket mlops-tfstate-econolic в AWS Console: регіон eu-north-1, Bucket Versioning Enabled, шифрування SSE-S3](screenshots/01_s3_state_bucket_console.png)

## 3. Розгортання `vpc/` (`19` ресурсів)

Після `terraform init -reconfigure` і перевірки плану (`Plan: 19 to add, 0 to change, 0 to destroy.`) виконано `terraform apply` у `vpc/`. Усі 19 ресурсів створилися з першого разу (активація NAT Gateway зайняла 43 с):

```text
Apply complete! Resources: 19 added, 0 changed, 0 destroyed.

Outputs:
azs             = ["eu-north-1a", "eu-north-1b"]
nat_public_ips  = ["13.63.217.152"]
private_subnets = ["subnet-0bbde2abb5f36a9fa", "subnet-009da018c90215eee"]
public_subnets  = ["subnet-06887f61709bb902b", "subnet-0d3027588324c4a4b"]
vpc_cidr_block  = "10.0.0.0/16"
vpc_id          = "vpc-08539ea7f6f5edfda"
```

![Завершення terraform apply у vpc/: 19 ресурсів створено, експортовано vpc_id, public_subnets і private_subnets](screenshots/02_vpc_apply_output.jpg)

Карта ресурсів у AWS Console підтверджує повну топологію: `mlops-eks-vpc` (`10.0.0.0/16`), DNS hostnames і DNS resolution увімкнені, 4 підмережі у 2 AZ, 3 таблиці маршрутизації (`public` → IGW `mlops-eks-vpc`, `private` → NAT Gateway `mlops-eks-vpc-eu-north-1a`).

![Карта ресурсів VPC у AWS Console: 4 підмережі в eu-north-1a та eu-north-1b, таблиці маршрутизації, IGW і NAT Gateway](screenshots/03_vpc_console_resource_map.png)

## 4. Розгортання `eks/` через `terraform_remote_state` (`48` ресурсів)

У папці `eks/` виконано `terraform init -reconfigure` і `terraform plan`. Блок `data "terraform_remote_state" "vpc"` успішно прочитав `vpc_id = "vpc-08539ea7f6f5edfda"` та `private_subnets` із `s3://mlops-tfstate-econolic/vpc/terraform.tfstate` і сформував план на 48 ресурсів.

![План terraform plan у eks/: 48 ресурсів до створення, vpc_id автоматично отримано через terraform_remote_state](screenshots/04_eks_plan_remote_state.png)

### Кейс відновлення після обриву з’єднання / закінчення токена та спрацювання S3 state lock

Під час першого `terraform apply` у `eks/` (тривалість розгортання EKS перевищує 10–15 хв) сплив 15-хвилинний тимчасовий STS-токен сесії `aws login`, а наступний запуск перервався через втрату з’єднання. Це дало змогу на практиці перевірити механізм безпеки та штатну процедуру аварійного відновлення Terraform.

**Крок 1. Захист від пошкодження state (`use_lockfile = true`).** Під час повторного запуску нативне S3-блокування відхилило операцію з кодом HTTP `412 PreconditionFailed`, показавши активний `.tflock` (`eks/terraform.tfstate.tflock`) і запобігши одночасному запису в state.

![Спрацювання нативного S3 state lock після перерваного apply: HTTP 412 PreconditionFailed і метадані блокування](screenshots/04b_state_lock_detected.jpg)

**Крок 2. Діагностика перед розблокуванням.** Перевірено відсутність живих процесів `terraform` на хості, стан кластера в AWS (`goit-mlops-eks` уже був `ACTIVE` і записаний у `eks/terraform.tfstate`) та вміст state у S3. Виявлено 4 «сирітські» node group-и й 4 launch template-и, які встигли створитися в AWS, але не потрапили у state через обрив.

**Крок 3. Очищення сирітських ресурсів і `force-unlock`.** Видалено 4 позастейтові node group-и та їхні launch template-и через AWS CLI (`aws eks delete-nodegroup`, `aws ec2 delete-launch-template`), оновлено токен, знято актуальний завислий lock другого перерваного запуску (`ddf3b51f-e9f0-080a-423b-7fbc2b3a2bd0`, після втрати з’єднання) командою `terraform force-unlock` і повторно виконано `terraform apply`.

![Успішне зняття завислого S3 lock командою terraform force-unlock перед повторним запуском apply](screenshots/04c_state_force_unlock.png)

**Крок 4. Штатне завершення.** Повторний `terraform apply` створив решту 8 ресурсів (обидві штатні managed node group-и `cpu-nodes` і `gpu-nodes`, 4 EKS-аддони `eks-pod-identity-agent`, `kube-proxy`, `coredns`, `vpc-cni` та output-и) без жодних помилок.

![Завершення terraform apply у eks/: усі аддони та node group-и створено, виведено cluster_arn, cluster_endpoint і команду configure_kubectl](screenshots/05_eks_apply_output.jpg)

Консоль AWS (вкладка **EKS → `goit-mlops-eks` → Compute**) підтвердила `0 Node health issues`, обидві node group-и (`cpu-nodes-...0005` і `gpu-nodes-...0007`) у статусі **`Active`** (AMI `1.35.11-20261216`) та обидва worker-вузли `t3.small` у статусі **`Ready`**.

![Консоль AWS EKS Compute: 0 Node health issues, обидва вузли t3.small у статусі Ready і обидві node group-и Active](screenshots/06_eks_console_compute.png)

## 5. Підключення та перевірка через `kubectl`

Виконано налаштування `kubeconfig` і перевірку кластера:

| Вузол | Статус | Версія | Приватний IP (підмережа) | Зовнішній IP | Мітки | Taint |
|---|---|---|---|---|---|---|
| `ip-10-0-2-111.eu-north-1.compute.internal` | `Ready` | `v1.35.11-eks-609cc31` | `10.0.2.111` (`eu-north-1a`, private) | `<none>` | `workload=gpu`, `accelerator=simulated-gpu` | `workload=gpu:NoSchedule` |
| `ip-10-0-4-94.eu-north-1.compute.internal` | `Ready` | `v1.35.11-eks-609cc31` | `10.0.4.94` (`eu-north-1b`, private) | `<none>` | `workload=cpu` | `<none>` |

Усі 8 системних подів у `kube-system` (`2× aws-node`, `2× coredns`, `2× eks-pod-identity-agent`, `2× kube-proxy`) працюють у статусі **`Running`** із `0` рестартів.

![Перевірка через kubectl: update-kubeconfig, current-context, обидва вузли Ready з мітками/taint та 8 системних подів у Running](screenshots/07_kubectl_nodes_pods.jpg)

## 6. Видалення ресурсів (`eks/` → `vpc/`) та аудит залишків

Видалення виконано у строгому зворотному порядку, щоб уникнути залежностей EKS від мережі VPC.

### Крок 1. Видалення `eks/` (`48` ресурсів)

Команда `terraform destroy` у папці `eks/` завершилася успішно: `Destroy complete! Resources: 48 destroyed.`

![Завершення terraform destroy у eks/: 48 ресурсів видалено](screenshots/08_eks_destroy.png)

### Крок 2. Видалення `vpc/` (`19` ресурсів)

Команда `terraform destroy` у папці `vpc/` завершилася успішно: `Destroy complete! Resources: 19 destroyed.` (NAT Gateway видалився за 1 хв 11 с, далі EIP, підмережі, IGW та VPC).

![Завершення terraform destroy у vpc/: 19 ресурсів видалено](screenshots/09_vpc_destroy.jpg)

### Крок 3. Контрольний аудит залишків у `eu-north-1`

| Перевірена категорія ресурсів | Результат після очищення |
|---|---|
| Amazon EKS clusters (`aws eks list-clusters`) | `[]` |
| EC2 instances (`pending/running/stopping/stopped`) | `[]` |
| NAT Gateways (`pending/available`) | `[]` |
| Elastic IP addresses | `[]` |
| EBS volumes | `[]` |
| Load Balancers (ELBv2) | `[]` |
| VPC з тегом `Project=mlops-course` | `[]` |
| EC2 Launch Templates (після прибирання 2 безкоштовних залишків перерваного запуску) | `[]` |

У S3 bucket `mlops-tfstate-econolic` залишилися лише два порожні state-файли (`vpc/terraform.tfstate` — 181 байт, `eks/terraform.tfstate` — 794 байти, без `.tflock`), що повністю входить у ліміт S3 Free Tier (0 USD) і готово для наступних лабораторних робіт.

![Консоль AWS EKS після видалення інфраструктури: Clusters (0) — активних кластерів немає](screenshots/10_aws_console_clusters_zero.png)

## 7. Перевірка відповідності критеріям завдання

- Офіційний модуль `terraform-aws-modules/vpc/aws` (`5.21.0`) — виконано.
- Офіційний модуль `terraform-aws-modules/eks/aws` (`20.37.2`) — виконано.
- Окремі конфігурації `vpc/` (5 файлів) і `eks/` (6 файлів) без кореневого `main.tf` — виконано.
- VPC експортує `vpc_id`, `public_subnets`, `private_subnets` — виконано.
- EKS отримує дані VPC через `data "terraform_remote_state" "vpc"` — виконано.
- Дві node group-и (`cpu-nodes` і `gpu-nodes`) із обґрунтованою workload-ізоляцією під Free Plan — виконано.
- Успішні `init` / `apply` у порядку `vpc/` → `eks/` та `destroy` у порядку `eks/` → `vpc/` — виконано.
- Підключення `aws eks update-kubeconfig` і перевірка `kubectl get nodes` (`Ready`) — виконано.
- `README.md` з інструкціями запуску, перевірки й видалення та цей `report.md` зі скриншотами — виконано.
