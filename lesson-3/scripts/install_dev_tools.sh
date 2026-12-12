#!/usr/bin/env bash
# Check the active environment without changing system packages.
set -euo pipefail
cd "$(dirname "$0")/.."

check() {
    local hint=$1
    shift
    if ! "$@"; then
        printf 'ERROR: %s\n' "$hint" >&2
        failed=1
    fi
}

main() {
    local failed=0
    printf '\n[%s] Checking dependencies\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    check "Install Docker Desktop or Docker Engine with the Docker CLI." docker --version
    check "Install the Compose V2 plugin (docker compose)." docker compose version
    check "Install Python 3.13 and activate its virtual environment." python3 --version
    check "Run python3 -m ensurepip --upgrade inside the virtual environment." pip3 --version
    check "Use Python >=3.13. For the pinned wheels use 3.13." python3 -c \
        'import sys; sys.exit(0 if sys.version_info >= (3, 13) else 1)'
    check "Run poetry install or python3 -m pip install -r requirements.txt in a venv." \
        python3 - <<'PY'
import importlib
import sys
from pathlib import Path

missing = []
for line in Path("requirements.txt").read_text().splitlines():
    package, _, version = line.partition("==")
    if package not in {"torch", "torchvision", "pillow"}:
        continue
    try:
        module = importlib.import_module("PIL" if package == "pillow" else package)
        print(f"{package} {module.__version__}")
        if module.__version__ != version:
            missing.append(line)
    except (ImportError, OSError, RuntimeError, AttributeError) as error:
        print(f"{package}: {error}", file=sys.stderr)
        missing.append(line)
if missing:
    sys.exit("Required: " + ", ".join(missing))
PY
    if (( failed )); then
        echo "Setup incomplete."
        return 1
    fi
    echo "All checks passed."
}

main 2>&1 | tee -a install.log
