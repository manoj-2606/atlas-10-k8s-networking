#!/bin/bash
########################################################
# Atlas-10: Deploy Services — kubectl apply (NO Helm)
# Progressive staged deployment: namespace + both services
########################################################
set -euo pipefail

RG_NAME="${1:?Usage: deploy-services.sh <rg> <aks> <acr-login>}"
AKS_NAME="${2}"
ACR_LOGIN="${3}"

SELF_DIR="${BUILD_SOURCESDIRECTORY}/atlas-10-k8s-networking"
K8S_DIR="${SELF_DIR}/k8s"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Deploy Services (kubectl apply)"
echo "══════════════════════════════════════════════════"

az aks get-credentials --resource-group "${RG_NAME}" --name "${AKS_NAME}" --overwrite-existing

# Replace ACR placeholder in manifests
echo "[1/4] Templating ACR login server..."
find "${K8S_DIR}" -name "*.yaml" -exec sed -i "s|__ACR_LOGIN_SERVER__|${ACR_LOGIN}|g" {} +

echo "[2/4] Applying namespace..."
kubectl apply -f "${K8S_DIR}/namespace.yaml"

echo "[3/4] Deploying backend..."
kubectl apply -f "${K8S_DIR}/backend/"
kubectl rollout status deployment/atlas-backend -n atlas --timeout=120s

echo "[4/4] Deploying frontend..."
kubectl apply -f "${K8S_DIR}/frontend/"
kubectl rollout status deployment/atlas-frontend -n atlas --timeout=120s

echo ""
echo "Services deployed:"
kubectl get pods,svc -n atlas -o wide
echo "✅ Both services running — no NetworkPolicy applied yet (open network)"
