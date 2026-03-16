# Game Day Playbook

A Game Day is a structured exercise where the team deliberately injects failures into a staging environment to validate system resilience, test runbooks, and build confidence in the system's failure modes.

## Roles

| Role | Responsibility |
|------|----------------|
| **Chaos Lead** | Runs experiments, controls blast radius, calls abort |
| **SLO Watcher** | Eyes on Grafana dashboards throughout the session |
| **On-call Engineer** | Responds as if this were a real incident |
| **Scribe** | Documents observations, timeline, and surprises |

## Schedule

| Time | Activity |
|------|----------|
| T-30m | Pre-flight checklist, Grafana dashboards open, Slack war-room created |
| T-0 | Steady-state snapshot captured (`make snapshot`) |
| T+5m | First experiment injected |
| T+15m | Observation period — note auto-recovery behaviour |
| T+20m | Experiment ends, recovery confirmed |
| T+30m | Report generated (`make report`), retrospective starts |
| T+60m | Action items assigned, findings committed to repo |

---

## Pre-Experiment Checklist

See [runbooks/pre-experiment-checklist.md](./runbooks/pre-experiment-checklist.md)

## Post-Experiment Checklist

See [runbooks/post-experiment-checklist.md](./runbooks/post-experiment-checklist.md)

---

## Experiment Selection Guide

Choose experiments based on risk areas and upcoming changes:

```
Deploying new service mesh?     → Run network-delay, network-loss
Scaling the cluster?            → Run cpu-stress, pod-kill
Adding a new stateful workload? → Run pod-memory-hog, io-chaos
Quarterly resilience check?     → Run all experiments sequentially
```

## Blast Radius Control

Always inject at the smallest scope first, expanding only if the system handles it:

```
Scope 1: Single pod in a single replica deployment (safe)
Scope 2: 50% of pods in a deployment            (moderate)
Scope 3: All pods in a deployment               (high — confirm runbook exists)
Scope 4: All pods in a namespace                (extreme — exec approval required)
```

## Abort Criteria

Stop the experiment **immediately** if any of the following occur:

- [ ] Availability drops below 99.5% for more than 60 seconds
- [ ] p99 latency exceeds 5 seconds
- [ ] Error budget is at risk of full exhaustion within the month
- [ ] A Kubernetes node becomes NotReady
- [ ] On-call engineer cannot contain the incident within 10 minutes
- [ ] Real production traffic is accidentally affected

**Abort command:**
```bash
make abort-litmus       # for Litmus experiments
make abort-chaos-mesh   # for Chaos Mesh experiments
```

---

## Finding Documentation

After each Game Day, document every unexpected behaviour as a finding:

```markdown
## Finding: [Short title]

**Experiment:** pod-kill
**Severity:** High / Medium / Low
**Observed:** [What actually happened]
**Expected:** [What should have happened]
**Root Cause:** [Why the gap exists]
**Action Item:** [Ticket/PR reference, owner, due date]
```

Commit findings to `reports/YYYY-MM-DD-game-day.md`.
