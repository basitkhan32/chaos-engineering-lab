#!/usr/bin/env bash
# preflight.sh — Verify SLO steady state before injecting chaos.
# Exits 0 if all checks pass, 1 if any check fails.

set -euo pipefail

PROMETHEUS="${PROMETHEUS:-http://localhost:9090}"
AVAILABILITY_THRESHOLD="${AVAILABILITY_THRESHOLD:-99.9}"
LATENCY_THRESHOLD_MS="${LATENCY_THRESHOLD_MS:-500}"
ERROR_BUDGET_MIN_PCT="${ERROR_BUDGET_MIN_PCT:-20}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

pass() { echo -e "${GREEN}  PASS${NC} $1"; }
fail() { echo -e "${RED}  FAIL${NC} $1"; FAILED=1; }
warn() { echo -e "${YELLOW}  WARN${NC} $1"; }

query_prometheus() {
  local query="$1"
  curl -sf "${PROMETHEUS}/api/v1/query" \
    --data-urlencode "query=${query}" \
    | jq -r '.data.result[0].value[1] // "0"'
}

echo ""
echo "=========================================="
echo "  Chaos Engineering — Pre-flight Check"
echo "  Prometheus: ${PROMETHEUS}"
echo "=========================================="
echo ""

FAILED=0

# ---------------------------------------------------------------------------
# 1. HTTP Availability
# ---------------------------------------------------------------------------
echo "[ 1/5 ] HTTP Availability (threshold: >= ${AVAILABILITY_THRESHOLD}%)"

AVAILABILITY=$(query_prometheus \
  'sum(rate(http_requests_total{status_code!~"5.."}[5m])) / sum(rate(http_requests_total[5m])) * 100')

if [ "$AVAILABILITY" = "0" ] || [ -z "$AVAILABILITY" ]; then
  warn "No http_requests_total metric found — skipping availability check (instrument your service)"
else
  if awk "BEGIN{exit !($AVAILABILITY >= $AVAILABILITY_THRESHOLD)}"; then
    pass "Availability: ${AVAILABILITY}%"
  else
    fail "Availability: ${AVAILABILITY}% — below threshold ${AVAILABILITY_THRESHOLD}%"
  fi
fi

# ---------------------------------------------------------------------------
# 2. p99 Latency
# ---------------------------------------------------------------------------
echo "[ 2/5 ] p99 Latency (threshold: <= ${LATENCY_THRESHOLD_MS}ms)"

P99_S=$(query_prometheus \
  'histogram_quantile(0.99, sum by(le)(rate(http_request_duration_seconds_bucket[5m])))')
P99_MS=$(awk "BEGIN{printf \"%.0f\", $P99_S * 1000}")

if [ "$P99_MS" = "0" ]; then
  warn "No latency histogram found — skipping (expose http_request_duration_seconds_bucket)"
else
  if awk "BEGIN{exit !($P99_MS <= $LATENCY_THRESHOLD_MS)}"; then
    pass "p99 latency: ${P99_MS}ms"
  else
    fail "p99 latency: ${P99_MS}ms — above threshold ${LATENCY_THRESHOLD_MS}ms"
  fi
fi

# ---------------------------------------------------------------------------
# 3. Pod Restart Rate
# ---------------------------------------------------------------------------
echo "[ 3/5 ] Pod Restart Rate (threshold: 0 restarts in last 15m)"

RESTARTS=$(query_prometheus \
  'sum(increase(kube_pod_container_status_restarts_total[15m]))')
RESTARTS_INT=$(awk "BEGIN{printf \"%.0f\", $RESTARTS}")

if [ "$RESTARTS_INT" -gt 0 ] 2>/dev/null; then
  fail "Pod restarts in last 15m: ${RESTARTS_INT} — investigate before injecting chaos"
else
  pass "Pod restarts: 0"
fi

# ---------------------------------------------------------------------------
# 4. Active Critical Alerts
# ---------------------------------------------------------------------------
echo "[ 4/5 ] Active Critical Alerts (threshold: 0)"

CRITICAL_ALERTS=$(query_prometheus \
  'count(ALERTS{severity="critical", alertstate="firing"}) or vector(0)')

if [ "$CRITICAL_ALERTS" -gt 0 ] 2>/dev/null; then
  fail "Active critical alerts: ${CRITICAL_ALERTS} — resolve before running experiment"
else
  pass "Critical alerts: 0"
fi

# ---------------------------------------------------------------------------
# 5. Error Budget Remaining
# ---------------------------------------------------------------------------
echo "[ 5/5 ] Error Budget Remaining (threshold: >= ${ERROR_BUDGET_MIN_PCT}%)"

# Error budget consumed = (1 - actual_availability_30d) / (1 - slo_target)
BUDGET_CONSUMED=$(query_prometheus \
  '(1 - (sum(rate(http_requests_total{status_code!~"5.."}[30d])) / sum(rate(http_requests_total[30d])))) / (1 - 0.999) * 100')

if [ "$BUDGET_CONSUMED" = "0" ]; then
  warn "No 30d data for error budget — skipping (metric too young or not instrumented)"
else
  BUDGET_REMAINING=$(awk "BEGIN{printf \"%.1f\", 100 - $BUDGET_CONSUMED}")
  if awk "BEGIN{exit !($BUDGET_REMAINING >= $ERROR_BUDGET_MIN_PCT)}"; then
    pass "Error budget remaining: ${BUDGET_REMAINING}%"
  else
    fail "Error budget remaining: ${BUDGET_REMAINING}% — below ${ERROR_BUDGET_MIN_PCT}%. Do not proceed."
  fi
fi

# ---------------------------------------------------------------------------
# Result
# ---------------------------------------------------------------------------
echo ""
echo "=========================================="
if [ "$FAILED" -eq 0 ]; then
  echo -e "${GREEN}  PREFLIGHT PASSED — safe to inject chaos${NC}"
  echo "=========================================="
  echo ""
  exit 0
else
  echo -e "${RED}  PREFLIGHT FAILED — DO NOT inject chaos${NC}"
  echo "  Resolve the failing checks and re-run: make preflight"
  echo "=========================================="
  echo ""
  exit 1
fi
