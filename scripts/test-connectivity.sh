#!/bin/bash
########################################################
# Atlas-10: Connectivity Test — Structured Pass/Fail Matrix
# Modes: (none)=all-open, --expect-blocked, --partial, --ingress
########################################################
set -euo pipefail

MODE="${1:-open}"
INGRESS_IP="${2:-}"

echo "══════════════════════════════════════════════════"
echo "  Atlas-10 — Connectivity Test [mode: ${MODE}]"
echo "══════════════════════════════════════════════════"

PASS=0
FAIL=0
TOTAL=0

test_connection() {
  local SRC_LABEL="$1"
  local DST="$2"
  local PORT="$3"
  local EXPECT="$4"
  local DESC="$5"
  TOTAL=$((TOTAL + 1))

  # Use a debug pod to test connectivity
  RESULT=$(kubectl run "test-${TOTAL}" --image=busybox:1.36 --rm -it --restart=Never -n atlas \
    --labels="app=${SRC_LABEL}" \
    -- wget -qO- --timeout=5 "http://${DST}:${PORT}/health" 2>/dev/null && echo "OPEN" || echo "BLOCKED")

  if [[ "${EXPECT}" == "OPEN" && "${RESULT}" == *"OPEN"* ]] || \
     [[ "${EXPECT}" == "BLOCKED" && "${RESULT}" == *"BLOCKED"* ]]; then
    STATUS="✅ PASS"
    PASS=$((PASS + 1))
  else
    STATUS="❌ FAIL"
    FAIL=$((FAIL + 1))
  fi

  printf "%-35s → %-30s | Expected: %-8s | Got: %-8s | %s\n" \
    "${DESC}" "${DST}:${PORT}" "${EXPECT}" "${RESULT}" "${STATUS}"
}

echo ""
echo "┌─────────────────────────────────────────────────────────────────────────────────────┐"
echo "│                            CONNECTIVITY TEST MATRIX                                  │"
echo "├───────────────────────────────┬──────────────────────┬──────────┬──────────┬─────────┤"
echo "│ Source → Destination          │ Target               │ Expected │ Actual   │ Result  │"
echo "├───────────────────────────────┴──────────────────────┴──────────┴──────────┴─────────┤"

case "${MODE}" in
  open|--open)
    test_connection "atlas-frontend" "backend-svc.atlas" "8000" "OPEN"    "frontend → backend"
    test_connection "atlas-backend"  "frontend-svc.atlas" "80"  "OPEN"    "backend → frontend"
    ;;
  --expect-blocked)
    test_connection "atlas-frontend" "backend-svc.atlas" "8000" "BLOCKED" "frontend → backend"
    test_connection "atlas-backend"  "frontend-svc.atlas" "80"  "BLOCKED" "backend → frontend"
    ;;
  --partial)
    test_connection "atlas-frontend" "backend-svc.atlas" "8000" "OPEN"    "frontend → backend"
    test_connection "atlas-backend"  "frontend-svc.atlas" "80"  "BLOCKED" "backend → frontend"
    ;;
  --ingress)
    if [[ -n "${INGRESS_IP}" ]]; then
      echo "  Testing external access via Ingress IP: ${INGRESS_IP}"
      HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' --connect-timeout 5 "http://${INGRESS_IP}/" || echo "000")
      if [[ "${HTTP_CODE}" =~ ^(200|301|302)$ ]]; then
        echo "  ✅ PASS: / returned HTTP ${HTTP_CODE}"
        PASS=$((PASS + 1))
      else
        echo "  ❌ FAIL: / returned HTTP ${HTTP_CODE}"
        FAIL=$((FAIL + 1))
      fi
      TOTAL=$((TOTAL + 1))

      HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' --connect-timeout 5 "http://${INGRESS_IP}/api/health" || echo "000")
      if [[ "${HTTP_CODE}" =~ ^(200)$ ]]; then
        echo "  ✅ PASS: /api/health returned HTTP ${HTTP_CODE}"
        PASS=$((PASS + 1))
      else
        echo "  ❌ FAIL: /api/health returned HTTP ${HTTP_CODE}"
        FAIL=$((FAIL + 1))
      fi
      TOTAL=$((TOTAL + 1))
    fi
    ;;
esac

echo "└─────────────────────────────────────────────────────────────────────────────────────┘"
echo ""
echo "Results: ${PASS}/${TOTAL} passed, ${FAIL}/${TOTAL} failed"

if [[ ${FAIL} -gt 0 ]]; then
  echo "❌ Connectivity test FAILED"
  exit 1
fi

echo "✅ All connectivity tests passed"
