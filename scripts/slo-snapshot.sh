#!/usr/bin/env bash
# slo-snapshot.sh — Capture SLO metrics at a point in time.
# Writes a JSON file to reports/output/ for use in generate-report.sh.

set -euo pipefail

PROMETHEUS="${PROMETHEUS:-http://localhost:9090}"
TIMESTAMP=$(date -u +"%Y%m%dT%H%M%SZ")
LABEL="${SNAPSHOT_LABEL:-before}"   # 'before' or 'after'
OUTPUT_DIR="reports/output"
OUTPUT_FILE="${OUTPUT_DIR}/snapshot-${LABEL}-${TIMESTAMP}.json"

mkdir -p "$OUTPUT_DIR"

query() {
  local name="$1"
  local q="$2"
  local val
  val=$(curl -sf "${PROMETHEUS}/api/v1/query" \
    --data-urlencode "query=${q}" \
    | jq -r '.data.result[0].value[1] // "N/A"')
  echo "  \"${name}\": \"${val}\""
}

echo "Capturing SLO snapshot (${LABEL}) at ${TIMESTAMP}..."

cat > "$OUTPUT_FILE" <<EOF
{
  "timestamp": "${TIMESTAMP}",
  "label": "${LABEL}",
  "prometheus": "${PROMETHEUS}",
  "metrics": {
$(query "availability_5m" 'sum(rate(http_requests_total{status_code!~"5.."}[5m])) / sum(rate(http_requests_total[5m])) * 100'),
$(query "availability_1h" 'sum(rate(http_requests_total{status_code!~"5.."}[1h])) / sum(rate(http_requests_total[1h])) * 100'),
$(query "error_rate_5m" 'sum(rate(http_requests_total{status_code=~"5.."}[5m])) / sum(rate(http_requests_total[5m])) * 100'),
$(query "p50_latency_ms" 'histogram_quantile(0.50, sum by(le)(rate(http_request_duration_seconds_bucket[5m]))) * 1000'),
$(query "p95_latency_ms" 'histogram_quantile(0.95, sum by(le)(rate(http_request_duration_seconds_bucket[5m]))) * 1000'),
$(query "p99_latency_ms" 'histogram_quantile(0.99, sum by(le)(rate(http_request_duration_seconds_bucket[5m]))) * 1000'),
$(query "rps" 'sum(rate(http_requests_total[5m]))'),
$(query "pod_restarts_15m" 'sum(increase(kube_pod_container_status_restarts_total[15m]))'),
$(query "running_pods" 'sum(kube_pod_status_phase{phase="Running"})'),
$(query "cpu_usage_cores" 'sum(rate(container_cpu_usage_seconds_total{container!=""}[5m]))'),
$(query "memory_usage_bytes" 'sum(container_memory_working_set_bytes{container!=""})'),
$(query "error_budget_consumed_pct" '(1 - (sum(rate(http_requests_total{status_code!~"5.."}[30d])) / sum(rate(http_requests_total[30d])))) / (1 - 0.999) * 100')
  }
}
EOF

echo "Snapshot saved: ${OUTPUT_FILE}"
echo "$OUTPUT_FILE"
