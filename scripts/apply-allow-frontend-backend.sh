#!/bin/bash
########################################################
# Atlas-10: Allow Frontend → Backend + DNS
########################################################
set -euo pipefail

SELF_DIR="${BUILD_SOURCESDIRECTORY}"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Allow Frontend → Backend (port 8000)"
echo "══════════════════════════════════════════════════"

echo "[1/2] Allowing DNS egress (required for service name resolution)..."
kubectl apply -f "${SELF_DIR}/k8s/network-policies/04-allow-dns.yaml"

echo "[2/2] Allowing frontend → backend..."
kubectl apply -f "${SELF_DIR}/k8s/network-policies/02-allow-frontend-to-backend.yaml"

echo ""
echo "Active NetworkPolicies:"
kubectl get networkpolicies -n atlas
echo ""
echo "✅ DNS + Frontend → Backend allowed (ingress + egress)"