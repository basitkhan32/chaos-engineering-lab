# Post-Experiment Checklist

Complete after the experiment ends and before closing the war-room.

## Recovery Verification

- [ ] All pods are back to the expected replica count
  ```bash
  kubectl get pods -n <NS> -l <LABEL>
  ```
- [ ] No pods are in `Pending`, `CrashLoopBackOff`, or `Error` state
- [ ] HTTP availability has returned to ≥ 99.9%
- [ ] p99 latency has returned to baseline (≤ 500ms)
- [ ] No active `warning` or `critical` alerts remain in Alertmanager

Do not close the war-room until the system has been stable for **at least 5 minutes** post-experiment.

## After-Snapshot

Capture metrics **after** recovery for the SLO impact report:
```bash
make snapshot
# Output saved to reports/output/snapshot-after-<timestamp>.json
```

## Report Generation

```bash
make report
# Generates reports/output/YYYY-MM-DD-<experiment>-report.md
```

Review the report for:
- [ ] Availability dip duration and depth
- [ ] Latency percentile impact
- [ ] Time to recovery
- [ ] Alerts that fired (and ones that should have but didn't)
- [ ] Hypothesis outcome: **confirmed** or **falsified**

## Finding Documentation

For every unexpected behaviour, create a finding entry in the report:

```markdown
### Finding: [Short title]
- **Severity:** High / Medium / Low
- **Observed:** ...
- **Expected:** ...
- **Root cause:** ...
- **Action item:** [Owner] — [Ticket] — due [date]
```

## Action Items

- [ ] All findings have a ticket/PR and an owner
- [ ] Any configuration fixes are scheduled (not just noted)
- [ ] If hypothesis was falsified, re-run after fix is deployed
- [ ] Report committed to the repo:
  ```bash
  git add reports/output/YYYY-MM-DD-<experiment>-report.md
  git commit -m "docs: add game day report YYYY-MM-DD <experiment>"
  ```

## Debrief

Hold a 15-minute debrief immediately after the war-room:
1. What surprised us?
2. What worked well?
3. What should we automate next?
4. When do we run the next Game Day?
