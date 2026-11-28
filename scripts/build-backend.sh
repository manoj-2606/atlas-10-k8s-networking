#!/bin/bash
########################################################
# Atlas-10: Build Backend Image — Vendor Dockerfile
# Pre-downloads pip wheels, offline install, Trivy scan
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

# Vendor pip wheels
echo "[1/5] Downloading pip wheels..."
mkdir -p wheels
pip download -r requirements.txt \
  --python-version 312 --implementation cp --abi cp312 \
  --platform manylinux2014_x86_64 --only-binary=:all: \
  -d wheels/ \
  -i https://pypi.tuna.tsinghua.edu.cn/simple/ 2>/dev/null || \
pip download -r requirements.txt \
  --no-binary=:all: -d wheels/ 2>/dev/null || \
pip download -r requirements.txt -d wheels/

echo "[2/5] Building Docker image..."
docker build -t "${IMAGE}" -f Dockerfile .

echo "[3/5] Trivy vulnerability scan..."
trivy image --exit-code 0 --severity HIGH,CRITICAL "${IMAGE}" || true

echo "[4/5] Generating SBOM..."
trivy image --format cyclonedx --output backend-sbom.json "${IMAGE}" || true

echo "[5/5] Pushing to ACR..."
az acr login --name "${ACR_NAME}"
docker push "${IMAGE}"

echo "##vso[task.setvariable variable=BACKEND_IMAGE;isOutput=true]${IMAGE}"
echo "✅ Backend image pushed: ${IMAGE}"
