# Hypothesis: Network Delay

## Experiment Overview

| Field | Value |
|-------|-------|
| **Tool** | Litmus Chaos / Chaos Mesh |
| **Fault** | Inject 2000ms latency (± 200ms jitter) on egress traffic |
| **Target** | 50% of matching pods |
| **Blast Radius** | Namespaced — only egress traffic from labelled pods |
| **Duration** | 60s (configurable) |

---

## Steady State

| Metric | Threshold | Query |
|--------|-----------|-------|
| HTTP availability | ≥ 99.9% (5m window) | `sum(rate(http_requests_total{status_code!~"5.."}[5m])) / sum(rate(http_requests_total[5m])) * 100` |
| p99 latency baseline | ≤ 500ms | `histogram_quantile(0.99, sum by(le)(rate(http_request_duration_seconds_bucket[5m])))` |

---

## Hypothesis

> **"When 2000ms of network latency is injected into 50% of pods, downstream HTTP timeouts are handled gracefully: the circuit breaker opens, fallback responses are served, and end-user p99 latency does not exceed 3× baseline."**

### What we expect to see

1. Circuit breaker (Resilience4j / Istio / Envoy) detects latency exceeding its threshold and opens within ~10s
2. Fallback responses (cached or degraded) are served while the circuit is open
3. Client-visible p99 latency stays below 3× baseline (≤ 1.5s if baseline is 500ms)
4. No cascade failures propagate to upstream services
5. Circuit closes and full performance resumes within 30s of experiment end

### What would falsify this hypothesis

- p99 latency exceeds 3× baseline for more than 30 seconds
- Availability drops below 99.0% (timeouts converted to 5xx errors)
- Circuit breaker never opens (misconfigured or absent)
- Cascade: upstream service error rate increases due to slow dependency
- Retry storms: retry amplification causes request rate to spike > 2× normal

---

## Known Failure Modes This Validates

| Failure mode | Revealed when |
|--------------|---------------|
| Missing timeout on HTTP clients | Requests queue indefinitely; thread pool exhaustion |
| No circuit breaker | All traffic waits 2s+; latency cascades upstream |
| Retry without backoff | Retry storms amplify load on the already-slow service |
| Synchronous call chain | One slow service stalls the entire chain |
| Missing fallback/cache | Users get errors instead of degraded responses |

---

## Rollback

Network rules are removed automatically when the experiment ends. To abort early:
```bash
make abort-litmus    # or: make abort-chaos-mesh
```
