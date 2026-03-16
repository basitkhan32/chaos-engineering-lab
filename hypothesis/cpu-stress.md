# Hypothesis: CPU Stress

## Experiment Overview

| Field | Value |
|-------|-------|
| **Tool** | Litmus Chaos / Chaos Mesh |
| **Fault** | Consume 90% CPU across all cores in target pods |
| **Target** | 50% of matching pods |
| **Blast Radius** | Namespaced — CPU starved only in labelled pods |
| **Duration** | 60s (configurable) |

---

## Steady State

| Metric | Threshold | Query |
|--------|-----------|-------|
| HTTP availability | ≥ 99.9% (5m window) | `sum(rate(http_requests_total{status_code!~"5.."}[5m])) / sum(rate(http_requests_total[5m])) * 100` |
| p99 latency baseline | ≤ 500ms | `histogram_quantile(0.99, sum by(le)(rate(http_request_duration_seconds_bucket[5m])))` |
| HPA current replicas | ≤ 80% of max replicas | `kube_horizontalpodautoscaler_status_current_replicas / kube_horizontalpodautoscaler_spec_max_replicas * 100` |

---

## Hypothesis

> **"When 90% CPU load is injected into 50% of pods, the Horizontal Pod Autoscaler detects the saturation within 90 seconds and scales out. Service availability remains above 99.5% throughout, and performance returns to baseline within 120 seconds of experiment end."**

### What we expect to see

1. CPU throttling kicks in immediately (container stays within its CPU limit)
2. Latency increases as the application gets less CPU time for request processing
3. HPA fires a scale-out event within 60–90s (based on CPU target utilisation)
4. New pods come up and absorb traffic, reducing per-pod load
5. After experiment ends: CPU returns to baseline, HPA scales in over ~5m

### What would falsify this hypothesis

- HPA does not fire (missing CPU resource requests, or no HPA configured)
- Availability drops below 99.5% — CPU limits too low, starving the app
- p99 latency exceeds 10× baseline (app is CPU-bound for requests)
- New pods from HPA scale-out are also CPU-stressed (node is saturated)
- Scale-in happens too aggressively, causing oscillation

---

## Known Failure Modes This Validates

| Failure mode | Revealed when |
|--------------|---------------|
| Missing CPU `requests` on container | HPA has no metric to act on |
| CPU `limit` set too low | App throttled even under normal load |
| HPA `targetCPUUtilizationPercentage` too high | HPA fires too late |
| No HPA configured | Manual intervention required to scale |
| Noisy-neighbour isolation missing | CPU stress in one pod affects co-located pods |

---

## Rollback

CPU load stops when the experiment ends. No permanent resource changes. To abort early:
```bash
make abort-litmus    # or: make abort-chaos-mesh
```
