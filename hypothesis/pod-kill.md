# Hypothesis: Pod Kill

## Experiment Overview

| Field | Value |
|-------|-------|
| **Tool** | Litmus Chaos / Chaos Mesh |
| **Fault** | Kill 50% of pods matching the target label |
| **Target** | Any multi-replica Deployment |
| **Blast Radius** | Namespaced — affects only the labelled pods |
| **Duration** | 60s (configurable) |

---

## Steady State

Before this experiment runs, the system must satisfy **all** of the following:

| Metric | Threshold | Query |
|--------|-----------|-------|
| HTTP availability | ≥ 99.9% (5m window) | `sum(rate(http_requests_total{status_code!~"5.."}[5m])) / sum(rate(http_requests_total[5m])) * 100` |
| p99 latency | ≤ 500ms | `histogram_quantile(0.99, sum by(le)(rate(http_request_duration_seconds_bucket[5m])))` |
| Pod restart rate | 0 restarts in last 15m | `increase(kube_pod_container_status_restarts_total[15m]) == 0` |

---

## Hypothesis

> **"When 50% of pods in a Deployment are killed simultaneously, the service will remain available above 99.5% and return to full replica count within 60 seconds."**

### What we expect to see

1. Kubernetes detects the missing pods and schedules replacements within ~5–10s
2. The surviving pods absorb traffic during the replacement window
3. HTTP availability dips briefly (< 30s) but remains above 99.5%
4. The `KubePodCrashLooping` alert does **not** fire (pods terminate cleanly, not loop)
5. Full replica count is restored within 60 seconds

### What would falsify this hypothesis

- Availability drops below 99.5% for more than 30 seconds
- p99 latency exceeds 2× the baseline for more than 60 seconds
- Pod count does not recover within 120 seconds
- Client-visible error rate exceeds 0.5%

---

## Known Failure Modes This Validates

| Failure mode | Validated by |
|--------------|-------------|
| Single replica deployment | Expect downtime; reveals missing `replicas: 2+` |
| Missing `PodDisruptionBudget` | All pods may be killed simultaneously |
| Misconfigured readiness probe | Replacement pod added to LB before it's ready |
| Missing liveness probe | Unhealthy pod never replaced by kubelet |
| Session affinity without persistence | Active sessions lost on pod kill |

---

## Rollback

This experiment self-reverses — killed pods are automatically replaced by the ReplicaSet controller. No manual rollback required.

To abort mid-experiment:
```bash
make abort-litmus    # or: make abort-chaos-mesh
```
