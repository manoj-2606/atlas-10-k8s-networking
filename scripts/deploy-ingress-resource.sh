#!/bin/bash
########################################################
# Atlas-10: Deploy Ingress Resource + Wait for IP
# Path-based routing: / → frontend, /api → backend
########################################################
set -euo pipefail

SELF_DIR="${BUILD_SOURCESDIRECTORY}/atlas-10-k8s-networking"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Deploy Ingress Resource"
echo "══════════════════════════════════════════════════"

kubectl apply -f "${SELF_DIR}/k8s/ingress/ingress.yaml"

echo "Waiting for Ingress to sync..."
sleep 10

echo ""
echo "Ingress details:"
kubectl get ingress -n atlas
kubectl describe ingress atlas-ingress -n atlas
echo ""
echo "✅ Ingress resource deployed"
