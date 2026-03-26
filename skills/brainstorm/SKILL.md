---
name: brainstorm
description: "Identify growth opportunities by analyzing Mixpanel funnel data, user flows, session replays, and customer feedback for a given metric or product area. Use this skill when the user says 'find opportunities in...', 'where are users dropping off', 'explore [metric/funnel]', 'brainstorm [area]', 'what's happening in [funnel stage]', 'opportunity analysis', 'where should we experiment', or any request to investigate a funnel stage or metric area for experiment ideas."
---

# Brainstorm

Investigate a metric, funnel, or product area to identify ranked growth opportunities. Each opportunity comes with quantitative evidence, qualitative signals, session replay patterns, and a suggested hunch for further validation.

## Connectors

Read `shared-references/config.md` for all Notion collection IDs and Mixpanel configuration.

- **Mixpanel** (required) — Uses Run-Query (insights, funnels, flows), Get-User-Replays-Data, Get-Events, Get-Event-Details, Get-Query-Schema, Get-Property-Names.
- **Notion** (required) — Growth Research Backlog for publishing results, plus 4 customer feedback databases for qualitative signals.
- **Slack** (recommended) — internal context on prior discussions and related work.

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

Five phases: **Scope → Explore → Deep-Dive → Synthesize → Publish**. The research phases are what make this valuable — don't skip Explore or Deep-Dive.

---

Read `shared-references/events.md` for the full Mixpanel event reference.

---

## Phase 1: Scope

### Pre-flight: Research Backlog

Before scoping, verify the Research Backlog is accessible. Read `shared-references/research-backlog-config.md` and attempt a test query against the collection ID. If either fails, warn the user: "I can't reach the Research Backlog — I'll still run the analysis, but won't be able to publish results to Notion at the end." Then continue with the rest of the workflow.

The user names a metric or funnel area. Confirm:

1. **Which funnel stage(s)?** Map their request to the table above.
2. **Time window?** Default: last 30 days.
3. **Segments of interest?** Plan type, platform, new vs returning — or leave broad.
4. **Investigation goal?** Finding experiment ideas? Understanding a decline? Comparing segments?

Keep it conversational. If the user says "explore activation," infer what you can and ask about 1-2 genuinely ambiguous points. Don't present all 4 as a form.

---

## Phase 2: Explore

Launch 3 parallel subagents. Each returns its findings directly — do not write intermediate files.

### Parallelization Strategy

```
Subagent 1: Mixpanel funnels + segmentation (2a)
Subagent 2: Mixpanel flows analysis (2b)
Subagent 3: Customer feedback from Notion databases (2c)
```

### 2a. Mixpanel Funnels (Subagent 1)

Use `Get-Query-Schema` to understand query format, then `Run-Query`.

1. **Funnel query** for the specified area using events from the reference table. Get conversion rate at each step.
2. **Identify the biggest dropoff step** — lowest conversion rate between consecutive steps.
3. **Segment the funnel** by:
   - Plan type (free, growth, enterprise)
   - Platform (web, mobile)
   - New vs returning users
   - Any user-specified segment
4. **Trend comparison**: current 30 days vs prior 30 days. Is the dropoff getting worse, improving, or stable?
5. **Volume at each step**: how many users/domains enter each step? This determines the reach of any opportunity.

**Return:**
- Conversion rate at each step
- Biggest dropoff points (ranked by volume × dropoff rate)
- Segment differences (which segments have the worst conversion?)
- Trend direction (improving, stable, declining)
- Total volume for sample size context

### 2b. Mixpanel Flows (Subagent 2)

Run flows analysis from the key events in the funnel area.

1. **Post-dropoff flows**: What do users do AFTER the biggest dropoff step? Where do they go instead of converting?
2. **Success path flows**: What do converting users do differently? Are there common actions before conversion?
3. **Unexpected paths**: Any common navigation patterns that weren't expected?

**Return:**
- Top 3-5 alternative paths users take instead of converting
- Common actions that precede successful conversion
- Unexpected navigation patterns
- Differences between segments (if relevant)

### 2c. Customer Feedback (Subagent 3)

Query the 4 Notion feedback databases for the relevant feature/funnel area. See `shared-references/data-sources.md` for schemas and `shared-references/query-patterns.md` for SQL patterns.

**Priority order** (query in this order; stop early if sufficient evidence):

1. **In-Product Feedback** — Filter by `Strategy (Zap)` for the relevant product area, or keyword search on `feedback`/`feature`.
2. **Support Tickets** — Filter by `Category` (snake_case values). Look at ticket volume and `Num Back and Forths` as pain severity signals.
3. **NPS Comments** — `LIKE` search on `Comment` with topic keywords. No Category field on this database.
4. **Win/Loss Notes** — Only if the funnel area relates to competitive dynamics or deal outcomes.

See `shared-references/config.md` for collection IDs and `shared-references/data-sources.md` for full field schemas.

**Sufficient evidence**: 2+ sources confirming the same theme, or 3+ distinct accounts mentioning the problem, or 15+ support tickets in the category.

**Rate limiting**: Max 3-4 parallel Notion queries to avoid 429 errors.

**Return:**
- Themes (one section per theme)
- Representative quotes: *"quote"* — AccountName, $ARR
- Volume summary (X tickets, Y feedback entries)
- Bug vs. validation distinction (bugs listed separately — see experiment-brief for the test)
- "No evidence found" if databases came back empty

### Handling Sparse Data

- **Mixpanel returns no data for events**: Extend window to 60 or 90 days. If still nothing, events may not exist — note instrumentation gap.
- **No customer feedback found**: This is useful signal. Note it as: "No existing feedback on this topic — any experiment here would be a validation opportunity."
- **One subagent returns nothing**: Proceed with what you have. Note the gap.

---

## Phase 3: Deep-Dive

**Sequential phase** — depends on Explore results. Run after all 3 subagents complete.

For the **top 2-3 dropoff points** identified in Explore, run the session replay pipeline:

### Session Replay Pipeline

See `shared-references/replay-pipeline.md` for the full specification. Summary:

1. **Find users who dropped off**: Run a Mixpanel insights query filtering to users who completed step N but NOT step N+1. Break down by `$distinct_id`.
2. **Find users who converted**: Same query but for users who DID complete step N+1.
3. **Sample**: Pick 8-10 distinct_ids from the dropoff cohort + 3 from the conversion cohort.
4. **Fetch replays**: Call `Get-User-Replays-Data` for each distinct_id with the relevant date range. Skip and move on if a distinct_id returns empty.
5. **Analyze patterns**: Look for:
   - Time gaps >30s between events (hesitation)
   - Repeated events, 3+ times (confusion/retries)
   - Error events
   - Navigation to unexpected pages, search queries, help pages (can't find what they need)
   - Last 3-5 events before dropoff
6. **Compare cohorts**: What do converters do that dropoffs don't?

### Deep-Dive Output

For each dropoff point:
- Number of replays analyzed (dropoff vs conversion)
- Most common behavioral patterns in dropoff cohort
- Key differences between dropoff and conversion cohorts
- Specific moments of friction observed

---

## Phase 4: Synthesize

Rank opportunities by: **dropoff volume × segment importance** (ICP/high-ARR segments get 2x weight).

For each opportunity (aim for **3-5**):

1. **The problem** — specific, observable behavior with numbers. "42% of free-tier users drop off between Project Connected Data and User First Query" not "users struggle with activation."
2. **Quantitative evidence** — conversion rates, volumes, segment breakdowns. Use actual Mixpanel event names.
3. **Qualitative evidence** — feedback themes with account citations. Quote format: *"quote"* — AccountName, $ARR.
4. **Replay patterns** — what session replays revealed about why this happens. Count patterns: "6 of 8 dropoff users hesitated >30s at the data connection step."
5. **Suggested hunch** — phrased as: **"If we [X], then [Y], because [Z]"** so it feeds directly into the hunch skill.
6. **Estimated reach** — users or domains affected per month, from Mixpanel volume data.

### Thinking Trail

Include a "Decision Log" section at the end:
- Why these opportunities were ranked in this order
- Evidence that swayed the ranking
- Opportunities considered but deprioritized, and why
- Open questions or areas where more data would help

This trail is what makes revisiting this research useful months later.

---

## Phase 5: Publish

### Growth Research Backlog

Check `shared-references/research-backlog-config.md` for the Research Backlog collection ID. If the file doesn't exist or the database hasn't been created yet, ask the user to create it first (provide the schema: Title, Type, Status, Funnel Area, Source, Linked Experiment, Date Created).

Create a page:
- **Title**: "[Funnel Area] Opportunity Analysis — [YYYY-MM-DD]"
- **Type**: Opportunity
- **Status**: New
- **Funnel Area**: based on the investigation
- **Source**: Brainstorm
- **Date Created**: today

Write the full synthesis as the page body using Notion-flavored markdown. Fetch `notion://docs/enhanced-markdown-spec` if needed for syntax.

Share the Notion URL with the user when done.

---

## Writing Style

- Read `~/.claude/styles/ai-tropes.md` and `~/.claude/styles/notion.md` before writing output
- Every claim needs a number or a citation. No ungrounded assertions.
- Use actual Mixpanel event names throughout (e.g., `[dbt] Activation Reached`, not "activation rate")
- Suggested hunches should be specific enough to hand directly to the hunch skill
- Tables over prose for data presentation

## What's Next

After presenting ranked opportunities, suggest relevant next steps:

- **Opportunity with a clear hypothesis** → "Want me to validate this hunch?" → `/hunch [suggested hunch from the opportunity]`
- **Validated opportunity ready for experimentation** → "Want me to draft an experiment brief?" → `/experiment-brief [opportunity summary]`
- **Need more qualitative depth on a theme** → "Want me to pull detailed feedback on [topic]?" → `/customer-feedback [topic]`

## References

- `shared-references/config.md` — All Notion collection IDs and Mixpanel configuration
- `shared-references/events.md` — Mixpanel event reference
- `shared-references/data-sources.md` — Notion database schemas
- `shared-references/query-patterns.md` — SQL query patterns for Notion databases
- `shared-references/replay-pipeline.md` — Session replay analysis pipeline
