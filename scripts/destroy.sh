#!/bin/bash
########################################################
# Atlas-10: Destroy All Infrastructure
# Removes K8s resources + Terraform destroy
########################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Destroy Infrastructure"
echo "══════════════════════════════════════════════════"

export ARM_OIDC_TOKEN="$idToken"
export ARM_CLIENT_ID="${servicePrincipalId}"
export ARM_TENANT_ID="${tenantId}"
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"

cd "${TF_DIR}"

echo "[1/2] terraform init..."
terraform init -input=false \
  -backend-config="resource_group_name=rg-atlas-tfstate" \
  -backend-config="storage_account_name=atlastfstate2606" \
  -backend-config="container_name=tfstate" \
  -backend-config="key=atlas-10.tfstate" \
  -backend-config="use_oidc=true"

echo "[2/2] terraform destroy..."
terraform destroy -input=false -auto-approve \
  -var-file="environments/dev.tfvars"

echo "✅ All Atlas-10 resources destroyed"
