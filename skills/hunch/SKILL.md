---
name: hunch
description: "Validate or invalidate a gut feeling or hypothesis about user behavior using quantitative data, qualitative feedback, internal discussions, and competitive research. Use this skill when the user says 'validate this hunch', 'I think...', 'gut feeling that...', 'I have a hypothesis', 'I'm feeling like...', 'hunch about...', 'test this assumption', 'is it true that...', 'I suspect that...', or any statement expressing an unvalidated belief about user behavior or product performance."
---

# Hunch Validator

Take a gut feeling or hypothesis about user behavior and rigorously validate or invalidate it using quantitative data, qualitative signals, internal discussions, and competitive research. Output a verdict with a "Yes, And" refinement and optional experiment suggestions.

## Connectors

Read `shared-references/config.md` for all Notion collection IDs and Mixpanel configuration.

- **Mixpanel** (required) — Uses Run-Query, Get-User-Replays-Data, Get-Events, Get-Property-Names, Get-Query-Schema.
- **Notion** (required) — Growth Research Backlog for publishing, plus 4 customer feedback databases.
- **Slack** (required) — internal signal search for prior discussions and context.
- **Web Search/Fetch** (conditional) — competitive and industry research. Only used when the hunch involves competitive positioning, benchmarks, or feature parity.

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

Five phases: **Capture → Validate → Verdict → Suggest → Publish**. The validation step is the core — it runs 4 parallel research tracks to build a complete picture before passing judgment.

---

Read `shared-references/events.md` for the full Mixpanel event reference.

---

## Phase 1: Capture

### Pre-flight: Research Backlog

Before capturing the hunch, verify the Research Backlog is accessible. Read `shared-references/research-backlog-config.md` and attempt a test query against the collection ID. If either fails, warn the user: "I can't reach the Research Backlog — I'll still validate the hunch, but won't be able to publish results to Notion at the end." Then continue with the rest of the workflow.

The user states their hunch. Could range from vague ("I think our onboarding is confusing") to specific ("free-tier users who don't connect data within 24 hours never activate").

Parse the hunch into structured form:

1. **The belief** — what do they think is true?
2. **Assumed segment** — which users? (all, free tier, enterprise, new signups, etc.)
3. **Expected behavior** — what behavior would you observe if correct?
4. **Metric it would affect** — which metric moves if this is addressed?
5. **Testable prediction** — restate as: "If [belief] is true, we should see [observable pattern] in the data"

**Don't bureaucratize intuition.** If the hunch is vague, ask 1-2 clarifying questions to make it testable. Infer what you can from context. The goal is a testable prediction, not a filled-out form.

**If the hunch came from a brainstorm skill output**, check for a linked Research Backlog page and pull the context from there.

### Edge Cases

- **Too vague to test**: Ask the user to narrow it. "'Our product is confusing' — which part? For whom? What would 'less confusing' look like in the data?"
- **Already a known fact**: If the user says something easily verifiable ("I think activation rate is around 5%"), just check the number and confirm. Don't run the full pipeline.
- **Actually a bug report**: If it sounds like "I think X is broken," acknowledge it and suggest filing a bug rather than running a hunch validation.

---

## Phase 2: Validate

Launch 4 parallel subagents. Each returns its findings directly — do not write intermediate files.

### Parallelization Strategy

```
Subagent 1: Quantitative — Mixpanel data + session replays (2a)
Subagent 2: Qualitative — Customer feedback from Notion databases (2b)
Subagent 3: Internal signal — Slack search (2c)
Subagent 4: External signal — Competitive + industry research (2d)
```

### 2a. Quantitative (Subagent 1 — Mixpanel)

Based on the testable prediction from Phase 1, design 2-4 Mixpanel queries that would support or refute the hunch.

**Query design by hunch type:**

| Hunch Type | Query Strategy |
|---|---|
| "Users are confused by X" | Time-on-page around X, error rates, retry patterns (repeated events), funnel dropoff at X step |
| "Users want Y" | Adoption of related features, search behavior, conversion from discovery to usage |
| "Z is causing churn" | Retention analysis comparing users who experienced Z vs. those who didn't |
| "Feature A is underused" | Feature adoption rates, time-to-first-use, segment breakdown |
| "Segment S behaves differently" | Side-by-side funnel/metric comparison between segments |
| "Timing matters (e.g., within 24h)" | Cohort analysis based on time-to-action |

Use `Get-Query-Schema` to understand available report types, then `Run-Query`.

**Session replays** (if the hunch involves specific user interactions):
1. Find users matching the hunch's segment via Mixpanel query, broken down by `$distinct_id`
2. Pick 5-8 distinct_ids
3. Call `Get-User-Replays-Data` for each
4. Look for behavioral patterns that support or refute the hunch
5. See `shared-references/replay-pipeline.md` for full pipeline spec

**Return:**
- Query results with actual numbers
- What each result supports or contradicts
- Replay patterns observed (if applicable)
- Confidence level: Strong / Moderate / Weak

### 2b. Qualitative (Subagent 2 — Customer Feedback)

Query the 4 Notion feedback databases. See `shared-references/data-sources.md` for schemas, `shared-references/query-patterns.md` for SQL patterns.

**Priority order** (stop early if sufficient):

1. **In-Product Feedback** — Filter by `Strategy (Zap)` or keyword search on `feedback`/`feature`.
2. **Support Tickets** — Filter by `Category` (snake_case). Check `Num Back and Forths` for pain severity.
3. **NPS Comments** — `LIKE` on `Comment`. No Category field.
4. **Win/Loss Notes** — Only for competitive or deal-related hunches.

See `shared-references/config.md` for collection IDs and `shared-references/data-sources.md` for full field schemas.

**Weighting:**
- In-Product Feedback & Support Tickets → highest weight (direct customer voice)
- NPS → medium weight (sentiment signal)
- Win/Loss → high weight for competitive questions only
- ICP accounts (ARR >$25K) get priority

**Rate limiting**: Max 3-4 parallel Notion queries.

**Return:**
- Themes supporting the hunch
- Themes contradicting the hunch
- Representative quotes: *"quote"* — AccountName, $ARR
- Volume summary
- "No relevant feedback found" if empty — this is signal, not a gap

### 2c. Internal Signal (Subagent 3 — Slack)

Search Slack for prior discussions about this topic.

**High-signal channels** — see `shared-references/config.md` for the full channel list. Key channels for hunch validation:

**Search strategy:**
1. 1-2 targeted keyword searches via `slack_search_public_and_private`
2. Read relevant threads with `slack_read_thread`
3. Cap at 3 searches — if the first 2 are empty, that's useful signal

**Return:**
- Relevant discussions with thread links
- Prior art (has this been tried before?)
- Context that supports or contradicts the hunch
- "No prior discussion found" if empty

### 2d. External Signal (Subagent 4 — Competitive + Industry)

**Conditional**: Skip this subagent if the hunch is purely about internal user behavior (e.g., "users who do X tend to do Y"). Only run when the hunch involves competitive positioning, industry benchmarks, pricing, or feature parity. If skipped, note in the Validity Table: "External signal: Skipped — internal behavioral hunch."

**Web searches** (2-3 targeted):
1. `"[competitor] [relevant feature/area]"` — what do Amplitude, PostHog, Heap do here?
2. `"[industry] benchmark [relevant metric]"` — industry norms
3. `"[competitor] changelog [feature]"` — recent competitive moves

**Win/Loss check**: Query the Win/Loss database for competitive mentions related to the hunch topic.

**Fetch 1-2 high-signal pages** for detailed reading (competitor docs, benchmark reports).

**Return:**
- Competitive landscape for this area
- Industry benchmarks (if available)
- Recent competitive moves
- Frame as "signals" not "facts" — always cite source URLs

---

## Phase 3: Verdict

Merge all 4 research tracks into a single analysis.

### Validity Table

```markdown
| Signal Source | Supports | Contradicts | Neutral / No Data |
|---|---|---|---|
| Mixpanel data | [specific findings] | [specific findings] | |
| Session replays | [patterns observed] | | |
| Customer feedback | [themes + quotes] | [themes + quotes] | |
| Internal (Slack) | [discussions] | [discussions] | |
| Competitive/Industry | [findings] | [findings] | |
```

Every cell must reference a specific data point. No vague entries.

### Overall Verdict

Pick one:
- **Validated** — multiple sources confirm, strong quantitative signal
- **Partially Validated** — some support with important caveats or contradictions
- **Not Validated** — data contradicts the hunch or shows no signal
- **Insufficient Data** — not enough evidence either way

### Evidence Strength

Rate: **Strong / Moderate / Weak** based on:
- Number of confirming sources (3+ = strong, 2 = moderate, 1 = weak)
- Quality of quantitative data (large sample + clear signal = strong)
- Consistency across sources

### "Yes, And" Suggestions

This is the most important output. Don't just say "valid" or "invalid." Take what IS supported and refine it:

- "Your hunch about onboarding confusion is supported, AND the feedback data suggests the confusion is specifically around the data connection step, not the overall flow"
- "The data doesn't support your hunch about free tier churn, BUT it does show an interesting pattern: users who churn tend to be those who never created a second report"

Rules:
- Each "Yes, And" must be grounded in a specific finding from the research
- Suggest further investigation angles based on what the data revealed
- If the hunch is wrong, pivot to what the data DOES show — don't leave the user empty-handed

---

## Phase 4: Suggest

**Only run if:** the verdict is Validated or Partially Validated, OR the user explicitly asks for experiment suggestions.

Suggest 1-3 experiments:

For each:
- **Hypothesis**: "If we [X], then [Y], because [Z]"
- **Target metric**: specific Mixpanel event name + baseline from the research
- **Audience**: who's in the experiment
- **Rough design**: control vs treatment in plain language
- **What this would prove**: what question does the experiment answer?

**Format for experiment-brief handoff**: Structure these so when the user says "turn suggestion #2 into a brief," the experiment-brief skill can consume them with minimal re-specification. Include enough context that the Clarify phase can be mostly pre-filled.

---

## Phase 5: Publish

### Growth Research Backlog

Check `shared-references/research-backlog-config.md` for the Research Backlog collection ID.

Create a page:
- **Title**: "Hunch: [one-line summary of the belief]"
- **Type**: Hunch
- **Status**: Validated / Parked (based on verdict)
- **Funnel Area**: based on which funnel the hunch affects
- **Source**: Hunch (or Brainstorm if it came from a brainstorm opportunity)
- **Date Created**: today

If the hunch originated from a brainstorm page, set the relation link.

**Page body** (Notion-flavored markdown):
1. Structured hunch (the 5 fields from Phase 1)
2. Validity table
3. Overall verdict + evidence strength
4. "Yes, And" suggestions
5. Experiment suggestions (if any)
6. Decision log: key evidence that swayed the verdict, what was ambiguous, what would change the verdict if new data emerged

Fetch `notion://docs/enhanced-markdown-spec` if needed for syntax.

Share the Notion URL with the user when done.

---

## Writing Style

- Read `~/.claude/styles/ai-tropes.md` and `~/.claude/styles/notion.md` before writing
- The verdict should be confident. "Partially validated" with clear reasoning, not "it could go either way"
- Every claim in the validity table must trace to a specific data point or quote
- "Yes, And" suggestions should feel like a smart collaborator, not a checklist
- If the data contradicts the hunch, don't be diplomatic: "The data contradicts this. Here's why."

## What's Next

After delivering the verdict, suggest relevant next steps:

- **Validated hunch with experiment suggestions** → "Want me to turn suggestion #[N] into a full experiment brief?" → `/experiment-brief [suggestion summary]`
- **Partially validated — needs more data** → "Want me to pull deeper feedback on [specific angle]?" → `/customer-feedback [topic]`
- **Not validated — but interesting adjacent finding** → "The data showed something interesting about [finding]. Want me to validate that as a new hunch?" → `/hunch [new hunch]`

## References

- `shared-references/config.md` — All Notion collection IDs and Mixpanel configuration
- `shared-references/events.md` — Mixpanel event reference
- `shared-references/data-sources.md` — Notion database schemas
- `shared-references/query-patterns.md` — SQL query patterns
- `shared-references/replay-pipeline.md` — Session replay analysis pipeline
