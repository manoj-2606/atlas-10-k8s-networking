#!/bin/bash
########################################################
# Atlas-10: CoreDNS Resolution Debug
########################################################
set -euo pipefail

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — CoreDNS Resolution Debug"
echo "══════════════════════════════════════════════════"

echo ""
echo "[1/4] /etc/resolv.conf from a pod:"
kubectl run dns-resolv --image=busybox:1.36 --rm --restart=Never -n atlas -q -- \
  cat /etc/resolv.conf
echo ""

echo "[2/4] Short name resolution (backend-svc):"
kubectl run dns-short --image=busybox:1.36 --rm --restart=Never -n atlas -q -- \
  nslookup backend-svc 2>&1 || true
echo ""

echo "[3/4] FQDN resolution (backend-svc.atlas.svc.cluster.local):"
kubectl run dns-fqdn --image=busybox:1.36 --rm --restart=Never -n atlas -q -- \
  nslookup backend-svc.atlas.svc.cluster.local 2>&1 || true
echo ""

echo "[4/4] CoreDNS pod status:"
kubectl get pods -n kube-system -l k8s-app=kube-dns -o wide
echo ""

echo "✅ DNS debug complete"