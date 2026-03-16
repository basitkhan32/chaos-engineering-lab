# Chaos Engineering Report — YYYY-MM-DD

| Field | Value |
|-------|-------|
| **Date** | YYYY-MM-DD |
| **Experiment** | `pod-kill` / `network-delay` / `cpu-stress` / `pod-memory-hog` |
| **Tool** | Litmus Chaos / Chaos Mesh |
| **Target** | namespace=`staging`, label=`app=my-service` |
| **Duration** | 60s |
| **Run by** | @username |
| **Hypothesis** | :question: PENDING / :white_check_mark: CONFIRMED / :x: FALSIFIED |

---

## SLO Impact

| Metric | Baseline | During Chaos | After Recovery | SLO Threshold | Status |
|--------|----------|-------------|----------------|---------------|--------|
| Availability (5m) | 99.98% | __%  | __%  | ≥ 99.9% | ✅ / ❌ |
| Error Rate (5m) | 0.02% | __%  | __%  | ≤ 0.1%  | ✅ / ❌ |
| p50 Latency | 45ms  | __ms  | __ms | ≤ 200ms | ✅ / ❌ |
| p99 Latency | 210ms | __ms  | __ms | ≤ 500ms | ✅ / ❌ |
| Time to Recovery | — | — | __s | ≤ 120s  | ✅ / ❌ |

---

## Timeline

| Time (UTC) | Event |
|------------|-------|
| HH:MM:SS | Preflight check passed |
| HH:MM:SS | Steady-state snapshot captured |
| HH:MM:SS | **Chaos injected** |
| HH:MM:SS | First availability dip observed |
| HH:MM:SS | Alertmanager fired: `<alert name>` |
| HH:MM:SS | Auto-recovery triggered (HPA / restart / circuit breaker) |
| HH:MM:SS | **Chaos ended** |
| HH:MM:SS | Full replica count restored |
| HH:MM:SS | Availability returned to baseline |
| HH:MM:SS | Post-experiment snapshot captured |

---

## Hypothesis Outcome

**Hypothesis stated:** _"When X happens, the system will Y."_

**Outcome:** :white_check_mark: CONFIRMED / :x: FALSIFIED

**Justification:** _Describe what was observed and how it compares to the hypothesis._

---

## Findings

### Finding 1: [Short title]

- **Severity:** High / Medium / Low
- **Observed:** _What actually happened_
- **Expected:** _What should have happened_
- **Root cause:** _Why the gap exists_
- **Action item:** @owner — [JIRA-123](https://jira.internal/JIRA-123) — due YYYY-MM-DD

### Finding 2: [Short title]

> _Add one section per unexpected behaviour. Delete this section if none._

---

## Alerts Fired

| Alert Name | Severity | Fired at | Resolved at | Expected? |
|------------|----------|----------|-------------|-----------|
| KubePodCrashLooping | critical | HH:MM | HH:MM | Yes / No |
| HighP99Latency | warning | HH:MM | HH:MM | Yes / No |

---

## What Worked Well

- _..._
- _..._

## What Needs Improvement

- _..._
- _..._

---

## Action Items

| # | Description | Owner | Ticket | Due |
|---|-------------|-------|--------|-----|
| 1 | Add PodDisruptionBudget to `my-service` | @infra-team | JIRA-456 | YYYY-MM-DD |
| 2 | Reduce HPA CPU target from 80% to 60% | @platform | JIRA-457 | YYYY-MM-DD |
