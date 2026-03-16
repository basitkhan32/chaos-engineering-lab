# chaos-engineering-lab

Production-grade chaos engineering experiments for Kubernetes, implemented in both **Litmus Chaos** and **Chaos Mesh**. Each experiment follows the scientific method: define steady state → state hypothesis → inject fault → observe impact → learn.

> "If it hurts, do it more often." — Continuous chaos as a first-class CI concern.

## Experiments

| Experiment | Litmus | Chaos Mesh | What it validates |
|-----------|--------|------------|-------------------|
| Pod Kill | ✓ | ✓ | Service resilience to pod restarts; HPA/restart policies |
| Network Delay | ✓ | ✓ | Timeout configs, circuit breakers, retry logic |
| Network Loss | — | ✓ | Graceful degradation under packet loss |
| CPU Stress | ✓ | ✓ | Resource limits, HPA scale-out, noisy-neighbour isolation |
| Pod Memory Hog | ✓ | — | OOMKill handling, memory limits, eviction thresholds |
| IO Chaos | — | ✓ | Database resilience to slow/failing disk |

## Repository Layout

```
chaos-engineering-lab/
├── experiments/
│   ├── litmus/                     # ChaosEngine + ChaosExperiment CRDs
│   │   ├── pod-kill/
│   │   ├── network-chaos/
│   │   ├── cpu-stress/
│   │   └── pod-memory-hog/
│   └── chaos-mesh/                 # PodChaos / NetworkChaos / StressChaos CRDs
│       ├── pod-kill.yaml
│       ├── network-delay.yaml
│       ├── network-loss.yaml
│       ├── cpu-stress.yaml
│       └── io-chaos.yaml
├── hypothesis/                     # Steady-state + hypothesis per experiment
│   ├── pod-kill.md
│   ├── network-delay.md
│   └── cpu-stress.md
├── runbooks/
│   ├── pre-experiment-checklist.md
│   └── post-experiment-checklist.md
├── scripts/
│   ├── preflight.sh                # Verify SLO is healthy before injecting
│   ├── slo-snapshot.sh             # Capture metrics at a point in time
│   └── generate-report.sh         # Build markdown report from Prometheus data
├── reports/
│   └── REPORT_TEMPLATE.md         # Auto-filled by generate-report.sh
├── GAME_DAY_PLAYBOOK.md           # End-to-end GameDay process
└── .github/workflows/
    └── chaos-experiment.yaml       # CI: preflight → inject → monitor → report
```

## Safety Model

Every experiment is gated by three checks:

1. **Pre-flight** (`scripts/preflight.sh`) — refuses to run if availability < 99.9% or any pod is already crash-looping before the experiment starts
2. **Live abort** — the GitHub Actions workflow polls SLO metrics every 15 seconds during the experiment and calls `kubectl delete chaosengine` if availability drops below the `SLO_ABORT_THRESHOLD` (default 99.5%)
3. **Post-experiment hold** — waits for full recovery before marking the run green

## Quick Start

### Prerequisites

```bash
# Install Litmus Chaos Operator
kubectl apply -f https://litmuschaos.github.io/litmus/litmus-operator-v3.0.0.yaml

# OR install Chaos Mesh
helm repo add chaos-mesh https://charts.chaos-mesh.org
helm install chaos-mesh chaos-mesh/chaos-mesh -n chaos-testing --create-namespace
```

### Run an experiment manually

```bash
# Preflight check
make preflight

# Apply a Chaos Mesh pod-kill against the 'default' namespace
make chaos-mesh-pod-kill NS=default LABEL=app=nginx DURATION=60s

# Apply a Litmus pod-kill
make litmus-pod-kill NS=default LABEL=app=nginx DURATION=30
```

### Run via GitHub Actions

Trigger the `chaos-experiment` workflow manually from the Actions tab:
- Choose experiment: `pod-kill | network-delay | cpu-stress | pod-memory-hog`
- Choose tool: `litmus | chaos-mesh`
- Set duration and target namespace

A full SLO impact report is uploaded as a workflow artifact and posted as a PR comment.

## Steady-State Hypothesis

Every experiment starts with a **measurable steady state**:

| Metric | Healthy threshold |
|--------|------------------|
| HTTP availability | ≥ 99.9% over 5m |
| p99 latency | ≤ 500ms |
| Pod restart rate | 0 in last 15m |
| Error budget remaining | > 20% of monthly budget |

If any threshold is breached **before** the experiment, it does not run.

## Game Day

See [GAME_DAY_PLAYBOOK.md](./GAME_DAY_PLAYBOOK.md) for the full structured process used to run these experiments as a team.
