#!/bin/bash
########################################################
# Atlas-10: Build Backend Image — Vendor Dockerfile
########################################################
set -euo pipefail

ACR_LOGIN="${1:?Usage: build-backend.sh <acr-login-server> <acr-name>}"
ACR_NAME="${2:?Usage: build-backend.sh <acr-login-server> <acr-name>}"

SELF_DIR="${BUILD_SOURCESDIRECTORY}/atlas-10-k8s-networking"
APP_DIR="${BUILD_SOURCESDIRECTORY}/atlas-platform-app"
IMAGE="${ACR_LOGIN}/atlas-backend:${BUILD_BUILDID:-latest}"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Build Backend (Vendor Dockerfile)"
echo "══════════════════════════════════════════════════"

cd "${APP_DIR}"

echo "[1/7] Installing Trivy..."
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b /usr/local/bin

echo "[2/7] Downloading pip wheels..."
mkdir -p wheels
pip download -r requirements.txt \
  --python-version 312 --implementation cp --abi cp312 \
  --platform manylinux2014_x86_64 --only-binary=:all: \
  -d wheels/ \
  -i https://pypi.tuna.tsinghua.edu.cn/simple/ 2>/dev/null || \
pip download -r requirements.txt \
  --no-binary=:all: -d wheels/ 2>/dev/null || \
pip download -r requirements.txt -d wheels/

echo "[3/7] Copy vendor Dockerfile..."
cp "${SELF_DIR}/Dockerfile.backend" "${APP_DIR}/Dockerfile"

echo "[4/7] Building Docker image..."
docker build -t "${IMAGE}" .
docker tag "${IMAGE}" "${ACR_LOGIN}/atlas-backend:latest"

echo "[5/7] Trivy vulnerability scan..."
trivy image --exit-code 0 --severity HIGH,CRITICAL "${IMAGE}" || true

echo "[6/7] Generating SBOM..."
trivy image --format cyclonedx --output backend-sbom.json "${IMAGE}" || true

echo "[7/7] Pushing to ACR..."
az acr login --name "${ACR_NAME}"
docker push "${IMAGE}"
docker push "${ACR_LOGIN}/atlas-backend:latest"

echo "##vso[task.setvariable variable=BACKEND_IMAGE;isOutput=true]${IMAGE}"
echo "✅ Backend image pushed: ${IMAGE}"