---
name: business-pulse
description: "Provide a quick, data-grounded overview of how the self-serve business is performing. Use this skill whenever the user asks about the state of the business, wants a pulse check, asks 'how are things looking', 'what's going on in SS', 'business overview', 'weekly check-in', 'state of the business', or any variant of 'how's the business doing'. Also trigger on 'pulse check', 'metrics overview', or 'dashboard summary'."
---

# Business Pulse

Quick, opinionated overview of how the self-serve business is performing — pulling from Mixpanel dashboards, running experiments, customer feedback, and anomaly detection.

## Connectors

Read `shared-references/config.md` for all Notion collection IDs and Mixpanel configuration.

- **Mixpanel** (required) — Uses List-Dashboards, Get-Dashboard, Run-Query, Get-Issues.
- **Notion** (required) — Growth Experiment Roadmap for running experiments. Customer feedback databases for signal detection.
- **Slack** (recommended) — context on recent changes or incidents.

## Error Handling

When an MCP call fails, follow these rules before surfacing the error to the user:

| Error type | Behavior |
|---|---|
| **Timeout / 500** | Retry once. If it fails again, skip the source and note it as unavailable in the output. |
| **Rate limit (429)** | Wait 5 seconds, then retry. Max 2 retries before skipping. |
| **Empty result set** | Not an error. Treat as signal ("no data for this query") and continue. |
| **Malformed response** | Log the raw response, skip the source, and note the issue in the output. |
| **Missing connector** | Tell the user which connector is missing and what the output will lack without it. Proceed with available connectors. |

Never let a single failed source halt the entire skill. Degrade gracefully and note gaps in the final output.

## Workflow Overview

Three phases: **Gather → Contextualize → Synthesize**. The skill should take < 2 minutes total. Prioritize speed over exhaustiveness.

---

## Dashboard Preference Config

Check for `shared-references/dashboard-config.md`:
- **If it exists**, read and use the saved dashboard IDs.
- **If it doesn't exist**, call `List-Dashboards`, present the list, and ask the user to pick their core dashboards. Save the selection to `shared-references/dashboard-config.md`. Then continue with the selected dashboards — don't block the rest of the workflow.

---

## Phase 1: Gather

Run 3-4 parallel subagents. Each returns its findings directly — do not write intermediate files.

### Subagent 1 — Key Metrics

Read `shared-references/dashboard-config.md` for the list of core dashboards. For each:

1. Call `Get-Dashboard` to get the layout and understand what metrics are tracked
2. Call `Run-Query` to pull the underlying data

**Query strategy:**
- Pull each core metric for the **last 7 days** and the **prior 7 days**
- Also pull the **30-day trailing average** as a stability baseline
- Calculate: absolute change, % change, direction (↑↓→)
- Flag any metric that moved **>10%** in either direction

**Cover these categories** (map to whatever dashboards the user configured):
- Signup/activation funnel conversion rates
- Engagement metrics (report creation, dashboard creation, feature adoption)
- Retention (weekly or monthly, depending on what's tracked)
- Revenue-adjacent metrics (upgrades, purchases)

**Return:** A clean table of metrics with their current value, prior value, % change, and a flag for significant movers.

### Subagent 2 — Experiments in Flight

Query the Growth Experiment Roadmap for running experiments (see `shared-references/config.md` for the collection ID):

```sql
SELECT "Name", "Description", "Funnel Stage", "PM"
FROM "collection://[ROADMAP_ID]"
WHERE "Project Stage" = 'Running'
```

For each running experiment:
- Note the experiment name and which funnel stage it targets
- If the brief includes a goal metric definition, run a quick Mixpanel query to get the current state (treatment vs control if the variant property is known)
- Note how long the experiment has been running

**Return:** Experiment name, goal metric, duration, early read (if available).

### Subagent 3 — Customer Signal

Quick sweep of recent feedback (last 7 days) from the 4 Notion databases. This is a signal detection pass, not a deep analysis.

Run these queries in sequence (max 3-4 parallel to avoid rate limits). See `shared-references/config.md` for collection IDs and `shared-references/query-patterns.md` for query templates:

```sql
-- Recent In-Product Feedback volume + sentiment
SELECT "Sentiment", COUNT(*) as count
FROM "collection://[IN_PRODUCT_FEEDBACK_ID]"
WHERE "Created time" >= '[7 days ago]'
GROUP BY "Sentiment"
ORDER BY count DESC

-- Recent Support Ticket volume by category
SELECT "Category", COUNT(*) as count
FROM "collection://[SUPPORT_TICKETS_ID]"
WHERE "date:Created:start" >= '[7 days ago]'
GROUP BY "Category"
ORDER BY count DESC

-- Recent NPS scores
SELECT "Score", COUNT(*) as count
FROM "collection://[NPS_COMMENTS_ID]"
WHERE "date:Created:start" >= '[7 days ago]'
GROUP BY "Score"
ORDER BY "Score" DESC
```

Flag:
- Spikes in negative sentiment vs prior week
- New or unusual support categories trending up
- NPS score shifts

**Return:** Volume summaries, notable changes, flagged items.

### Subagent 4 — Issues & Anomalies

1. Call `Get-Issues` to check for data quality problems
2. Run a total event volume query for the last 7 days vs prior 7 days to spot unusual traffic patterns
3. Check if any key events (from the funnel reference table) have anomalous volume (>20% change)

**Return:** Data quality issues, traffic anomalies, flagged events.

---

## Phase 2: Contextualize

For any metric that moved >10%:

1. **Experiment check:** Is there a running experiment that targets this metric? If yes, the movement may be expected.
2. **Recent changes:** Search Slack `#shipped` and `#smb-growth-team` for product launches or changes in the past 7 days that could explain the movement.
3. **Pattern check:** Compare the movement to the same period in prior weeks. Is this a recurring day-of-week or seasonal pattern?

For each significant mover, attach one of these labels:
- **Explained by experiment** — name the experiment
- **Explained by recent change** — link to the Slack thread
- **Seasonal/cyclical** — note the pattern
- **Unknown cause** — flag for investigation

---

## Phase 3: Synthesize

Produce a structured overview. Deliver inline in the conversation (not to Notion unless the user asks).

### Output Structure

```
## TL;DR
[2-3 sentences. Confident, direct. State of the business in plain language. Lead with the most important thing.]

## Metrics Snapshot

| Metric | Current (7d) | Prior (7d) | Change | Context |
|---|---|---|---|---|
| [metric name] | [value] | [value] | ↑ +X% | [explanation or "stable"] |
| [metric name] | [value] | [value] | ↓ -X% | [explanation or "⚠️ unknown"] |
| [metric name] | [value] | [value] | → 0% | stable |

## Experiments Update
[For each running experiment: name, duration, early read if available. Keep to 1-2 lines per experiment.]

## Signals to Watch
[Anything warranting attention: metric anomalies with unknown causes, feedback spikes, data quality issues. If nothing notable, say "Nothing flagged this week."]

## Worth Investigating
[1-3 areas worth a deeper look. Phrase as brainstorm prompts:
- "Activation dropoff for free tier users increased 8% with no known cause — worth a brainstorm on the activation funnel"
- "Support tickets about ingestion spiked 3x this week — might surface an opportunity"]
```

### Writing Rules
- Read `~/.claude/styles/ai-tropes.md` before writing — avoid all listed tropes
- Use actual numbers everywhere. "Activation rate dropped 3.2pp to 4.1%" not "activation saw some decline"
- Be opinionated about what matters. Don't dump data — interpret it.
- If a metric moved and you can't explain why, say "Unknown cause" explicitly
- Tables should be clean and scannable
- TL;DR should be something you could say out loud in 10 seconds

## What's Next

Based on the pulse results, suggest relevant next steps:

- **Metric anomaly with unknown cause** → "Want me to brainstorm opportunities around [area]?" → `/brainstorm [area]`
- **Running experiment nearing completion** → "Want me to analyze [experiment name]?" → `/analyze-experiment [experiment name]`
- **Feedback spike detected** → "Want me to pull detailed feedback on [topic]?" → `/customer-feedback [topic]`
- **Hunch forming from the data** → "I have a hunch about [observation]. Want me to validate it?" → `/hunch [observation]`

## References

- `shared-references/config.md` — All Notion collection IDs and Mixpanel configuration
- `shared-references/events.md` — Mixpanel event reference
- `shared-references/data-sources.md` — Notion database schemas
- `shared-references/query-patterns.md` — SQL query patterns
- `shared-references/dashboard-config.md` — Saved dashboard preferences (created on first use)
