#!/bin/bash
########################################################
# Atlas-10: Full Connectivity Test Matrix
# Tests ALL paths and reports structured pass/fail table
########################################################
set -euo pipefail

INGRESS_IP="${1:-}"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Full Connectivity Matrix"
echo "══════════════════════════════════════════════════"

PASS=0
FAIL=0

run_test() {
  local NUM="$1" DESC="$2" CMD="$3" EXPECT="$4"

  RESULT=$(eval "${CMD}" 2>/dev/null && echo "SUCCESS" || echo "FAILURE")

  if [[ "${EXPECT}" == "SUCCESS" && "${RESULT}" == "SUCCESS" ]] || \
     [[ "${EXPECT}" == "FAILURE" && "${RESULT}" == "FAILURE" ]]; then
    printf "  [%s] %-50s %-10s %-10s ✅ PASS\n" "${NUM}" "${DESC}" "${EXPECT}" "${RESULT}"
    PASS=$((PASS + 1))
  else
    printf "  [%s] %-50s %-10s %-10s ❌ FAIL\n" "${NUM}" "${DESC}" "${EXPECT}" "${RESULT}"
    FAIL=$((FAIL + 1))
  fi
}

echo ""
printf "  %-4s %-50s %-10s %-10s %s\n" "#" "TEST" "EXPECTED" "ACTUAL" "RESULT"
echo "  ──── ────────────────────────────────────────────────── ────────── ────────── ──────"

# Internal tests via debug pod
run_test "T1" "frontend → backend:8000 (allowed)" \
  "kubectl run ft1 --image=busybox:1.36 --rm -it --restart=Never -n atlas --labels=app=atlas-frontend -- wget -qO- --timeout=5 http://backend-svc:8000/health" \
  "SUCCESS"

run_test "T2" "backend → frontend:80 (blocked)" \
  "kubectl run ft2 --image=busybox:1.36 --rm -it --restart=Never -n atlas --labels=app=atlas-backend -- wget -qO- --timeout=5 http://frontend-svc:80/" \
  "FAILURE"

run_test "T3" "frontend → external (blocked by deny-all egress)" \
  "kubectl run ft3 --image=busybox:1.36 --rm -it --restart=Never -n atlas --labels=app=atlas-frontend -- wget -qO- --timeout=5 http://google.com" \
  "FAILURE"

run_test "T4" "frontend DNS resolution (allowed)" \
  "kubectl run ft4 --image=busybox:1.36 --rm -it --restart=Never -n atlas -- nslookup backend-svc.atlas.svc.cluster.local" \
  "SUCCESS"

# External tests via Ingress
if [[ -n "${INGRESS_IP}" ]]; then
  run_test "T5" "Ingress → / (frontend, allowed)" \
    "curl -sf --connect-timeout 5 http://${INGRESS_IP}/" \
    "SUCCESS"

  run_test "T6" "Ingress → /api/health (backend, allowed)" \
    "curl -sf --connect-timeout 5 http://${INGRESS_IP}/api/health" \
    "SUCCESS"
fi

echo ""
TOTAL=$((PASS + FAIL))
echo "  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Results: ${PASS}/${TOTAL} passed | ${FAIL}/${TOTAL} failed"
echo "  ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

[[ ${FAIL} -eq 0 ]] && echo "✅ Full connectivity test PASSED" || { echo "❌ FAILED"; exit 1; }
