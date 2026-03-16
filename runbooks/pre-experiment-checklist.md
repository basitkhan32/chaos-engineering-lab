# Pre-Experiment Checklist

Complete every item before injecting any fault. If any item fails, **do not proceed**.

## Environment

- [ ] Confirmed target is **staging**, not production
- [ ] Team is present in the war-room Slack channel (`#chaos-game-day`)
- [ ] On-call engineer is aware the experiment is starting
- [ ] Grafana dashboards are open: Kubernetes Overview + Application SLO

## Steady State Verification

Run the automated preflight check:
```bash
make preflight
```

The script checks:
- [ ] HTTP availability ≥ 99.9% over the last 5 minutes
- [ ] p99 latency ≤ 500ms
- [ ] Zero pod restarts in the last 15 minutes
- [ ] No active `critical` alerts in Alertmanager
- [ ] Error budget remaining > 20% of monthly allocation

If any check fails, investigate and resolve before continuing.

## Target Validation

- [ ] Confirmed the target namespace and label selector are correct
  ```bash
  kubectl get pods -n <NS> -l <LABEL>
  ```
- [ ] Target deployment has `replicas >= 2`
- [ ] A PodDisruptionBudget exists for the target (or risk is accepted)
  ```bash
  kubectl get pdb -n <NS>
  ```

## Baseline Snapshot

Capture metrics **before** injecting chaos — required for the SLO impact report:
```bash
make snapshot
# Output saved to reports/output/snapshot-before-<timestamp>.json
```

## Abort Readiness

- [ ] Abort commands are ready to paste:
  ```bash
  make abort-litmus       # Litmus
  make abort-chaos-mesh   # Chaos Mesh
  ```
- [ ] SLO abort threshold is configured in the workflow (`SLO_ABORT_THRESHOLD=99.5`)
- [ ] Scribe is ready to log timeline

---

**Once all items are checked:** proceed with `make <experiment>`
