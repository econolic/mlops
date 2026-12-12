# Класифікація зображень у двох Docker-образах

**Домашнє завдання №1**

[Звіт про порівняння](report.md)

MobileNetV2 класифікує одне зображення на CPU. Обидва контейнери завантажують один файл TorchScript та повертають три найімовірніші класи ImageNet. На контрольному фото вони дали однакові результати, а оптимізований образ зайняв на **56,9% менше місця**.

## 1. Що містить проєкт

```text
lesson-3/
├── app/inference.py           # аргумент шляху, обробка зображення, top-3
├── model/model.pt             # готова модель TorchScript
├── scripts/
│   ├── install_dev_tools.sh   # перевірка середовища та журнал install.log
│   └── check_inference.py     # зіставлення локального і двох Docker-запусків
├── screenshots/               # скриншоти повторної перевірки для звіту
├── export_model.py            # експорт і перевірка збереженої моделі
├── example.jpg                # контрольне фото
├── pyproject.toml             # прямі залежності Poetry
├── poetry.lock                # зафіксовані версії
├── requirements.txt           # відповідні версії для pip у Docker
├── Dockerfile.fat
├── Dockerfile.slim
├── .dockerignore
├── .gitattributes
├── README.md
└── report.md
```

Команди виконуються з кореня репозиторію або каталогу у Bash чи Git Bash. Для запуску **лише в Docker** достатньо виконати перехід у папку та перейти до розділу 4. Модель уже є в архіві.

```bash
cd lesson-3
```

## 2. Локальне середовище

Потрібні Docker з Linux-контейнерами x86-64, команда `docker compose`, Bash, Python 3.13, pip і Poetry 2. Для першого встановлення пакетів, отримання ваг та збірки потрібен інтернет. Прогноз працює без мережі.

Перевірка Bash допускає Python від 3.13. Для однакових версій PyTorch у Windows та Linux середовище Poetry обмежене гілкою 3.13. Якщо інтерпретатор відсутній у PATH, перед запуском задайте в `PYTHON_313` повний шлях до нього. У прикладі Poetry встановлено як модуль Python.

```bash
export POETRY_VIRTUALENVS_IN_PROJECT=true
python -m poetry env use "${PYTHON_313:-3.13}"
python -m poetry check --lock
python -m poetry install --no-root
if [ -f .venv/Scripts/activate ]; then
    source .venv/Scripts/activate
else
    source .venv/bin/activate
fi
bash scripts/install_dev_tools.sh
bash scripts/install_dev_tools.sh
```

Кожен запуск додає блок із часом UTC до `install.log`. Успіх позначено `All checks passed.` Якщо бракує компонента, скрипт дає інструкцію і повертає ненульовий код. Повторний запуск зберігає наявні пакети.

## 3. Експорт і локальний прогноз

```bash
python3 export_model.py
python3 app/inference.py example.jpg
```

Експорт повторно створює `model/model.pt` з ваг `MobileNet_V2_Weights.IMAGENET1K_V2`. У режимі `eval()` модель трасується на тензорі форми `1 × 3 × 224 × 224`. Скрипт завантажує результат і звіряє вихід з оригіналом. Якщо потрібен лише прогноз із готовою моделлю, першу команду можна пропустити.

Скрипт прогнозу перетворює зображення на RGB, застосовує `weights.transforms()` і запускає модель без обчислення градієнтів. Поле `class_id` містить індекс класу від нуля, а `confidence` — його частку після softmax серед 1000 класів.

## 4. Збірка і запуск Docker

`Dockerfile.fat` встановлює пакети у повний `python:3.13`. У `Dockerfile.slim` окремий етап збірки встановлює їх у `/deps`. Фінальний `python:3.13-slim` отримує цей каталог, скрипт та модель. Фотографію обидва контейнери читають з диска в режимі лише для читання.

```bash
docker build -f Dockerfile.fat -t ml-infer-fat:1.0 .
docker build -f Dockerfile.slim -t ml-infer-slim:1.0 .
```

У Git Bash для Windows потрібно передати Docker шлях Windows і вимкнути автоматичну підміну шляхів контейнера. У Linux використовується поточний каталог Bash.

```bash
photo="$PWD/example.jpg"
if command -v cygpath >/dev/null; then
    photo="$(cygpath -w "$photo")"
    export MSYS_NO_PATHCONV=1
fi
docker run --rm --network none --mount "type=bind,src=$photo,dst=/data/example.jpg,readonly" ml-infer-fat:1.0 /data/example.jpg
docker run --rm --network none --mount "type=bind,src=$photo,dst=/data/example.jpg,readonly" ml-infer-slim:1.0 /data/example.jpg
```

Приклад результату кожного контейнера на `example.jpg`

```json
[
  {"class_id": 208, "label": "Labrador retriever", "confidence": 0.13198593},
  {"class_id": 209, "label": "Chesapeake Bay retriever", "confidence": 0.02743035},
  {"class_id": 273, "label": "dingo", "confidence": 0.02276345}
]
```

## 5. Перевірка збігів і розмірів

```bash
docker images | grep ml-infer
docker history ml-infer-fat:1.0
docker history ml-infer-slim:1.0
docker image inspect --format '{{.Size}} {{len .RootFS.Layers}}' ml-infer-fat:1.0 ml-infer-slim:1.0
```

Для автоматичного порівняння активуйте середовище з розділу 2 та зберіть обидва образи. Скрипт завершується з помилкою, якщо порядок класів змінився або абсолютна різниця `confidence` з локальним результатом перевищила `0.00001`.

```bash
python3 scripts/check_inference.py
```

## Джерело зображення

[YellowLabradorLooking new.jpg](https://commons.wikimedia.org/wiki/File:YellowLabradorLooking_new.jpg) з Wikimedia Commons. Фото Elf, похідна версія Djmirko, ретуш FT2. [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Файл перейменовано на `example.jpg` без зміни зображення.
