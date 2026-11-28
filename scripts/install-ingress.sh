#!/bin/bash
########################################################
# Atlas-10: Install NGINX Ingress Controller via Helm
########################################################
set -euo pipefail

RG_NAME="${1:?Usage: install-ingress.sh <rg-name> <aks-name>}"
AKS_NAME="${2:?Usage: install-ingress.sh <rg-name> <aks-name>}"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Install NGINX Ingress Controller"
echo "══════════════════════════════════════════════════"

# Get AKS credentials
az aks get-credentials --resource-group "${RG_NAME}" --name "${AKS_NAME}" --overwrite-existing

# Add Helm repo
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

# Install ingress controller
echo "[1/2] Installing NGINX Ingress Controller..."
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --set controller.replicaCount=1 \
  --set controller.nodeSelector."kubernetes\.io/os"=linux \
  --set controller.service.externalTrafficPolicy=Local \
  --wait --timeout 300s

# Wait for external IP
echo "[2/2] Waiting for LoadBalancer IP..."
for i in $(seq 1 30); do
  EXTERNAL_IP=$(kubectl get svc ingress-nginx-controller -n ingress-nginx -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
  if [[ -n "${EXTERNAL_IP}" && "${EXTERNAL_IP}" != "null" ]]; then
    echo "##vso[task.setvariable variable=INGRESS_IP;isOutput=true]${EXTERNAL_IP}"
    echo "✅ Ingress Controller ready: ${EXTERNAL_IP}"
    exit 0
  fi
  echo "  Waiting for IP... (${i}/30)"
  sleep 10
done

echo "⚠️ External IP not assigned after 5 minutes — check service"
kubectl get svc -n ingress-nginx
exit 1
