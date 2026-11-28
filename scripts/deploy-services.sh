#!/bin/bash
########################################################
# Atlas-10: Deploy Services — kubectl apply (NO Helm)
########################################################
set -euo pipefail

RG_NAME="${1:?Usage: deploy-services.sh <rg> <aks> <acr-login>}"
AKS_NAME="${2}"
ACR_LOGIN="${3}"

SELF_DIR="${BUILD_SOURCESDIRECTORY}"
K8S_DIR="${SELF_DIR}/k8s"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Deploy Services (kubectl apply)"
echo "══════════════════════════════════════════════════"

az aks get-credentials --resource-group "${RG_NAME}" --name "${AKS_NAME}" --overwrite-existing

echo "[1/6] Templating ACR login server..."
find "${K8S_DIR}" -name "*.yaml" -exec sed -i "s|__ACR_LOGIN_SERVER__|${ACR_LOGIN}|g" {} +

echo "[2/6] Applying namespace..."
kubectl apply -f "${K8S_DIR}/namespace.yaml"

echo "[3/6] Cleaning up old NetworkPolicies..."
kubectl delete networkpolicies --all -n atlas 2>/dev/null || true

echo "[4/6] Deploying backend..."
kubectl apply -f "${K8S_DIR}/backend/"
kubectl rollout status deployment/atlas-backend -n atlas --timeout=120s

echo "[5/6] Deploying frontend..."
kubectl apply -f "${K8S_DIR}/frontend/"
kubectl rollout status deployment/atlas-frontend -n atlas --timeout=120s

echo ""
echo "[6/6] Services deployed:"
kubectl get pods,svc -n atlas -o wide
echo "✅ Both services running — no NetworkPolicy applied yet (open network)"