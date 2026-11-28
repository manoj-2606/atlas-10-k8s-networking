#!/bin/bash
########################################################
# Atlas-10: Build Frontend Image — NGINX + Trivy Scan
########################################################
set -euo pipefail

ACR_LOGIN="${1:?Usage: build-frontend.sh <acr-login-server> <acr-name>}"
ACR_NAME="${2:?Usage: build-frontend.sh <acr-login-server> <acr-name>}"

SELF_DIR="${BUILD_SOURCESDIRECTORY}"
IMAGE="${ACR_LOGIN}/atlas-frontend:${BUILD_BUILDID:-latest}"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Build Frontend (NGINX Proxy)"
echo "══════════════════════════════════════════════════"

cd "${SELF_DIR}/frontend"

echo "[1/5] Installing Trivy..."
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin

echo "[2/5] Building Docker image..."
docker build -t "${IMAGE}" .
docker tag "${IMAGE}" "${ACR_LOGIN}/atlas-frontend:latest"

echo "[3/5] Trivy vulnerability scan..."
trivy image --exit-code 0 --severity HIGH,CRITICAL "${IMAGE}" || true

echo "[4/5] Generating SBOM..."
trivy image --format cyclonedx --output frontend-sbom.json "${IMAGE}" || true

echo "[5/5] Pushing to ACR..."
az acr login --name "${ACR_NAME}"
docker push "${IMAGE}"
docker push "${ACR_LOGIN}/atlas-frontend:latest"

echo "##vso[task.setvariable variable=FRONTEND_IMAGE;isOutput=true]${IMAGE}"
echo "✅ Frontend image pushed: ${IMAGE}"