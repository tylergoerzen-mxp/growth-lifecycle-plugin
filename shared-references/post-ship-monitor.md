# Post-Ship Monitor

A scheduled monitoring task created by the **analyze-experiment** skill when an experiment ships to 100%. Not a standalone skill — it's an extension of the analyze workflow.

## When to Create

The analyze-experiment skill offers to create this when:
- The experiment verdict is **Ship**
- The user confirms they want monitoring

## What It Does

Runs **weekly for 4 weeks** after an experiment ships to 100%. Each run:

1. **Re-queries the goal metric** from the experiment brief using Mixpanel Run-Query
   - Pulls the current value (post-ship, full traffic)
   - Compares to the pre-experiment baseline (from the brief)
   - Compares to the measured lift during the experiment

2. **Re-queries guardrail metrics** from the brief
   - Binary check: still within acceptable range?

3. **Posts a status update to Slack** in the configured channel

### Slack Message Format

```
📊 Post-Ship Monitor: [Experiment Name] — Week [N]/4

Goal metric ([event name]):
  Current: [value] | Baseline: [value] | Experiment lift: [value]
  Status: ✅ Holding (+X% vs baseline) / ⚠️ Declining (was +X%, now +Y%) / ❌ Regressed

Guardrails:
  [metric]: ✅ Stable / ❌ Regressed [X]pp

[If regression]: ⚠️ Goal metric has lost >50% of measured lift. Worth investigating.
[If stable]: Tracking as expected. [N] weeks remaining.
[If final week]: Final check complete. Experiment holding steady. Monitoring complete.
```

## How to Create

Use the scheduled tasks MCP:

```
mcp__scheduled-tasks__create_scheduled_task
  name: "Post-Ship Monitor: [Experiment Name]"
  description: "Weekly monitoring of [experiment name] after shipping to 100%"
  interval: "weekly"
  max_runs: 4
  prompt: |
    You are monitoring the post-ship health of the experiment "[Experiment Name]".

    Goal metric: [event name]
    Pre-experiment baseline: [value]
    Measured lift during experiment: [value] ([absolute]pp, [relative]%)
    Guardrail metrics: [list with baselines]
    Slack channel: [channel name]
    Experiment Notion link: [URL]

    Steps:
    1. Run a Mixpanel query (Project 8, workspace 3448413) for the goal metric
       over the last 7 days. Compare to baseline and experiment lift.
    2. Run queries for each guardrail metric. Check for regression.
    3. Post the status update to Slack using the format above.
    4. If the goal metric has lost >50% of the measured lift, add a warning flag.
```

## Regression Thresholds

- **Goal metric**: Flag if current lift vs baseline has declined to <50% of the experiment's measured lift
- **Guardrail metrics**: Flag any regression beyond the baseline (these are binary — no threshold)
- **Traffic anomaly**: If total traffic volume changed >20% vs experiment period, note it as a confound

## After Monitoring Completes

After 4 weeks, the scheduled task expires. The final Slack message should note:
- Whether the experiment's impact held, grew, or decayed
- Whether guardrails remained stable
- A recommendation: no action needed / worth investigating / consider reverting
