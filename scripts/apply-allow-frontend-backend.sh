#!/bin/bash
########################################################
# Atlas-10: Allow Frontend → Backend
# Opens BOTH ingress on backend AND egress on frontend
########################################################
set -euo pipefail

SELF_DIR="${BUILD_SOURCESDIRECTORY}"
K8S_DIR="${SELF_DIR}/k8s"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Allow Frontend → Backend (port 8000)"
echo "══════════════════════════════════════════════════"

kubectl apply -f "${SELF_DIR}/k8s/network-policies/02-allow-frontend-to-backend.yaml"

echo ""
echo "Active NetworkPolicies:"
kubectl get networkpolicies -n atlas
echo ""
echo "✅ Frontend → Backend allowed (ingress + egress)"
