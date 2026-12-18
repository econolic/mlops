#!/usr/bin/env bash
# Read-only check of local tools and HCL formatting without modifying the system or calling AWS.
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
    printf '[%s] Checking local MLOps Terraform/EKS tooling\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

    check "Install Terraform >= 1.10.0 and < 2.0.0 and add it to PATH." terraform version
    check "Install Terraform >= 1.10.0 and < 2.0.0." bash -c '
        ver=$(terraform version | head -n 1 | sed -E "s/^Terraform v([0-9]+)\.([0-9]+)\..*/\1 \2/")
        major=$(printf "%s" "$ver" | awk "{print \$1}")
        minor=$(printf "%s" "$ver" | awk "{print \$2}")
        [ "$major" -eq 1 ] && [ "$minor" -ge 10 ]
    '
    check "Install AWS CLI v2." aws --version
    check "Install kubectl CLI." kubectl version --client
    check "Format Terraform files with: terraform fmt -recursive ." terraform fmt -check -recursive .

    if (( failed )); then
        echo "Environment check incomplete."
        return 1
    fi
    echo "All local checks passed."
}

main
