#!/bin/bash
########################################################
# Atlas-10: Allow DNS + Allow Ingress → Frontend
# Two policies applied together (DNS must come first)
########################################################
set -euo pipefail

SELF_DIR="${BUILD_SOURCESDIRECTORY}"
K8S_DIR="${SELF_DIR}/k8s"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Allow DNS + Ingress → Frontend"
echo "══════════════════════════════════════════════════"

echo "[1/2] Allowing DNS egress (all pods → CoreDNS)..."
kubectl apply -f "${SELF_DIR}/k8s/network-policies/04-allow-dns.yaml"

echo "[2/2] Allowing Ingress Controller → Frontend (port 80)..."
kubectl apply -f "${SELF_DIR}/k8s/network-policies/03-allow-ingress-to-frontend.yaml"

echo ""
echo "Active NetworkPolicies:"
kubectl get networkpolicies -n atlas
echo ""
echo "✅ DNS + Ingress → Frontend allowed"
