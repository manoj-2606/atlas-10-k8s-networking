#!/bin/bash
########################################################
# Atlas-10: Apply Deny-All NetworkPolicy
# Zero-trust baseline — blocks all ingress + egress
########################################################
set -euo pipefail

SELF_DIR="${BUILD_SOURCESDIRECTORY}"
K8S_DIR="${SELF_DIR}/k8s"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Apply Deny-All (Zero-Trust Baseline)"
echo "══════════════════════════════════════════════════"

kubectl apply -f "${SELF_DIR}/k8s/network-policies/01-deny-all.yaml"

echo ""
echo "Active NetworkPolicies in atlas namespace:"
kubectl get networkpolicies -n atlas
echo ""
echo "⚠️  All traffic is now BLOCKED — no pod can reach anything"
echo "✅ deny-all applied"
