#!/bin/bash
########################################################
# Atlas-10: Terraform Init / Plan / Apply + Export Outputs
# Runs inside AzureCLI@2 with OIDC (addSpnToEnvironment: true)
########################################################
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TF_DIR="${SCRIPT_DIR}/../terraform"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Infrastructure Provisioning"
echo "══════════════════════════════════════════════════"

# OIDC environment for Terraform
export ARM_USE_OIDC=true
export ARM_CLIENT_ID="${servicePrincipalId}"
export ARM_TENANT_ID="${tenantId}"
export ARM_SUBSCRIPTION_ID="$(az account show --query id -o tsv)"

cd "${TF_DIR}"

echo "[1/4] terraform init..."
terraform init -input=false \
  -backend-config="resource_group_name=rg-atlas-tfstate" \
  -backend-config="storage_account_name=atlastfstate2606" \
  -backend-config="container_name=tfstate" \
  -backend-config="key=atlas-10.tfstate" \
  -backend-config="use_oidc=true"

echo "[2/4] terraform validate..."
terraform validate

echo "[3/4] terraform plan..."
terraform plan -input=false \
  -var-file="environments/dev.tfvars" \
  -out=tfplan

echo "[4/4] terraform apply..."
terraform apply -input=false -auto-approve tfplan

# Export outputs for downstream stages
RG_NAME=$(terraform output -raw resource_group_name)
ACR_NAME=$(terraform output -raw acr_name)
ACR_LOGIN=$(terraform output -raw acr_login_server)
AKS_NAME=$(terraform output -raw aks_cluster_name)
AKS_FQDN=$(terraform output -raw aks_fqdn)

echo "##vso[task.setvariable variable=RG_NAME;isOutput=true]${RG_NAME}"
echo "##vso[task.setvariable variable=ACR_NAME;isOutput=true]${ACR_NAME}"
echo "##vso[task.setvariable variable=ACR_LOGIN;isOutput=true]${ACR_LOGIN}"
echo "##vso[task.setvariable variable=AKS_NAME;isOutput=true]${AKS_NAME}"
echo "##vso[task.setvariable variable=AKS_FQDN;isOutput=true]${AKS_FQDN}"

echo "✅ Infrastructure ready: AKS=${AKS_NAME} ACR=${ACR_LOGIN}"
