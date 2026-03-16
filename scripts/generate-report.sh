#!/usr/bin/env bash
# generate-report.sh — Build a markdown SLO impact report from before/after snapshots.
# Requires: jq, two snapshot JSON files in reports/output/

set -euo pipefail

OUTPUT_DIR="reports/output"
EXPERIMENT="${EXPERIMENT:-unknown}"
TOOL="${TOOL:-unknown}"
NS="${NS:-default}"
LABEL="${LABEL:-unknown}"
DURATION="${DURATION:-60}"
HYPOTHESIS_OUTCOME="${HYPOTHESIS_OUTCOME:-}"  # 'confirmed' | 'falsified' | leave blank for manual

# ---------------------------------------------------------------------------
# Find the most recent before/after snapshots
# ---------------------------------------------------------------------------
BEFORE_FILE=$(ls -t "${OUTPUT_DIR}"/snapshot-before-*.json 2>/dev/null | head -1 || true)
AFTER_FILE=$(ls -t "${OUTPUT_DIR}"/snapshot-after-*.json 2>/dev/null | head -1 || true)

if [ -z "$BEFORE_FILE" ] || [ -z "$AFTER_FILE" ]; then
  echo "ERROR: Need both a 'before' and 'after' snapshot."
  echo "  Run: SNAPSHOT_LABEL=before make snapshot"
  echo "  Run experiment..."
  echo "  Run: SNAPSHOT_LABEL=after make snapshot"
  exit 1
fi

jq_get() { jq -r ".metrics.${1} // \"N/A\"" "$2"; }

# Before metrics
B_AVAIL=$(jq_get availability_5m "$BEFORE_FILE")
B_P50=$(jq_get p50_latency_ms "$BEFORE_FILE")
B_P99=$(jq_get p99_latency_ms "$BEFORE_FILE")
B_ERR=$(jq_get error_rate_5m "$BEFORE_FILE")
B_RPS=$(jq_get rps "$BEFORE_FILE")
B_PODS=$(jq_get running_pods "$BEFORE_FILE")
B_BUDGET=$(jq_get error_budget_consumed_pct "$BEFORE_FILE")

# After metrics
A_AVAIL=$(jq_get availability_5m "$AFTER_FILE")
A_P50=$(jq_get p50_latency_ms "$AFTER_FILE")
A_P99=$(jq_get p99_latency_ms "$AFTER_FILE")
A_ERR=$(jq_get error_rate_5m "$AFTER_FILE")
A_RPS=$(jq_get rps "$AFTER_FILE")
A_PODS=$(jq_get running_pods "$AFTER_FILE")
A_BUDGET=$(jq_get error_budget_consumed_pct "$AFTER_FILE")

BEFORE_TS=$(jq -r .timestamp "$BEFORE_FILE")
AFTER_TS=$(jq -r .timestamp "$AFTER_FILE")
REPORT_DATE=$(date -u +"%Y-%m-%d")
REPORT_FILE="${OUTPUT_DIR}/${REPORT_DATE}-${EXPERIMENT}-${TOOL}-report.md"

# Determine hypothesis outcome badge
case "${HYPOTHESIS_OUTCOME}" in
  confirmed) BADGE=":white_check_mark: **CONFIRMED**" ;;
  falsified)  BADGE=":x: **FALSIFIED**" ;;
  *)          BADGE=":question: **PENDING REVIEW**" ;;
esac

# ---------------------------------------------------------------------------
# Write report
# ---------------------------------------------------------------------------
cat > "$REPORT_FILE" <<EOF
# Chaos Engineering Report

| Field | Value |
|-------|-------|
| **Date** | ${REPORT_DATE} |
| **Experiment** | \`${EXPERIMENT}\` |
| **Tool** | ${TOOL} |
| **Target** | namespace=\`${NS}\`, label=\`${LABEL}\` |
| **Duration** | ${DURATION}s |
| **Hypothesis** | ${BADGE} |

---

## SLO Impact

| Metric | Before | After | Delta |
|--------|--------|-------|-------|
| Availability (5m) | ${B_AVAIL}% | ${A_AVAIL}% | $(awk "BEGIN{printf \"%.3f\", $A_AVAIL - $B_AVAIL}")% |
| Error Rate (5m) | ${B_ERR}% | ${A_ERR}% | $(awk "BEGIN{printf \"%.3f\", $A_ERR - $B_ERR}")% |
| p50 Latency | ${B_P50}ms | ${A_P50}ms | $(awk "BEGIN{printf \"%.0f\", $A_P50 - $B_P50}")ms |
| p99 Latency | ${B_P99}ms | ${A_P99}ms | $(awk "BEGIN{printf \"%.0f\", $A_P99 - $B_P99}")ms |
| Request Rate | ${B_RPS} rps | ${A_RPS} rps | $(awk "BEGIN{printf \"%.2f\", $A_RPS - $B_RPS}") rps |
| Running Pods | ${B_PODS} | ${A_PODS} | $(awk "BEGIN{printf \"%.0f\", $A_PODS - $B_PODS}") |
| Error Budget Consumed | ${B_BUDGET}% | ${A_BUDGET}% | $(awk "BEGIN{printf \"%.3f\", $A_BUDGET - $B_BUDGET}")% |

> Snapshots: before=\`${BEFORE_TS}\` after=\`${AFTER_TS}\`

---

## Steady-State Thresholds

| Check | Threshold | Before | After | Status |
|-------|-----------|--------|-------|--------|
| Availability | ≥ 99.9% | ${B_AVAIL}% | ${A_AVAIL}% | $(awk "BEGIN{print ($A_AVAIL >= 99.9) ? \"✅ Pass\" : \"❌ Fail\"}") |
| p99 Latency | ≤ 500ms | ${B_P99}ms | ${A_P99}ms | $(awk "BEGIN{print ($A_P99 <= 500) ? \"✅ Pass\" : \"❌ Fail\"}") |

---

## Timeline

| Time (UTC) | Event |
|------------|-------|
| \`${BEFORE_TS}\` | Steady-state snapshot captured |
| | ← _Chaos injected_ |
| | _Add observations here during experiment_ |
| | ← _Chaos ended_ |
| \`${AFTER_TS}\` | Recovery snapshot captured |

---

## Hypothesis Outcome

<!-- Fill in after experiment -->

**Outcome:** ${BADGE}

**What happened:**
> _Describe what was observed during the experiment._

**What we expected:**
> _Re-state the hypothesis._

**Difference from expectation:**
> _Describe any deviations._

---

## Findings

<!-- Add one entry per unexpected behaviour -->

### Finding 1: _[Title]_

- **Severity:** High / Medium / Low
- **Observed:** _..._
- **Expected:** _..._
- **Root cause:** _..._
- **Action item:** [Owner] — [Ticket] — due [date]

---

## Action Items

| # | Description | Owner | Ticket | Due |
|---|-------------|-------|--------|-----|
| 1 | _..._ | _..._ | _..._ | _..._ |

---

## Raw Snapshots

- Before: \`${BEFORE_FILE}\`
- After: \`${AFTER_FILE}\`
EOF

echo ""
echo "Report generated: ${REPORT_FILE}"
echo ""
cat "$REPORT_FILE"
