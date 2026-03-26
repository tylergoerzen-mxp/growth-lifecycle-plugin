---
name: experiment-brief
description: "Draft a complete growth experiment brief from a short idea, then publish it to the Growth Experiment Roadmap in Notion. Use this skill whenever the user mentions experiment briefs, growth experiments, A/B tests they want to write up, experiment ideas, or wants to add something to the experiment roadmap. Also trigger when the user says things like 'I have an idea for an experiment', 'let's write up an experiment', 'add this to the experiment roadmap', 'draft a brief for...', or anything involving turning a product idea into a structured experiment plan. Even if they just say 'experiment' or 'brief' in the context of growth work, use this skill."
---

# Experiment Brief Generator

Turn a short experiment idea into a thorough, research-backed brief and publish it to the Growth Experiment Roadmap in Notion.

## Connectors

Read `shared-references/config.md` for all Notion collection IDs and Mixpanel configuration.

This skill depends on external connectors. Check availability before starting research — if any required connector is missing, tell the user which ones need to be connected and what the brief will lack without them.

- **Notion** (required) — creating the brief, querying customer feedback databases, checking prior experiments
- **Mixpanel** (required) — pulling baseline metrics and traffic volumes.
- **Slack** (recommended) — searching team discussions for prior art, stakeholder context, and customer escalations
- **Code browsing** (optional) — understanding the relevant product experience in `mixpanel/analytics`. Skip if the experiment doesn't involve product code changes.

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

Five phases: **Clarify → Research → Draft → Confirm → Publish**. Don't skip phases — the research step is what separates a good brief from a generic one.

---

## Phase 1: Clarify the Idea

The user's idea might be a single sentence. Use these five questions as a mental checklist — read their message, check each one, and ask about the 1-2 that are genuinely ambiguous:

1. **What's the observation or problem?** What did they notice that sparked this idea?
2. **What's the proposed change?** What would we actually build or modify?
3. **Who does this affect?** Which users, what segment, what funnel stage?
4. **What does success look like?** What metric should move, and in what direction?
5. **How confident are they?** Is this based on data they've seen, or more of a hunch?

Parse whatever the user gives you, fill in what you can infer, then ask about the gaps. Keep it conversational — don't present all 5 as a form to fill out.

If the idea is already well-specified, move straight to research with a quick confirmation: "Here's what I'm working with — does this capture it?"

### Pre-filled Input from Hunch Skill

If the user is turning a hunch validation's experiment suggestion into a brief, the input will include structured fields (hypothesis, target metric, audience, rough design). When this structured input is provided:

1. **Skip most clarification** — the hunch skill already did the research and framing
2. **Confirm quickly**: "I have this from the hunch validation — does this still capture what you want to test?" and show the structured input
3. **Set a `Source` link** — when publishing to Notion, add a link back to the hunch validation page in the brief's Supporting Evidence section
4. **Carry forward evidence** — the hunch validation page contains quantitative and qualitative evidence. Reference it in the brief's Supporting Evidence rather than re-running the same queries. The Research phase can focus on filling gaps (e.g., baseline metrics for MDE calculations) rather than repeating work.

**Multi-stage ideas:** If the experiment spans multiple funnel stages (e.g., an activation change that also impacts retention), identify the primary stage where impact is measured — usually where the intervention directly acts. Classify as that stage. Note cross-stage implications in the brief's Supporting Evidence and guardrail metrics.

---

## Phase 2: Research

Run research across multiple tracks. The goal is to ground every section of the brief in real data, not assumptions.

### Parallelization Strategy

These research tracks are independent — launch them as parallel subagents to cut research time. Each subagent returns its findings directly — do not write intermediate files.

```
Subagent 1: Mixpanel baseline queries (2a)
Subagent 2: Customer feedback Notion queries (2b) — query in priority order, stop early if sufficient
Subagent 3: Slack search (2c) + Prior experiments check (2d) — both are quick lookups
Subagent 4: Code browsing (2e) — skip if the experiment doesn't touch product code
```

### Subagent Return Format

Each subagent returns a structured result so the main agent can merge efficiently:

**Mixpanel subagent returns:**
- Baseline metrics (copy-paste-ready for brief, with actual event names)
- Unit of analysis used and why
- Trend interpretation (stable, growing, declining)
- Traffic volume for sample size calculations
- Flagged anomalies or data gaps

**Feedback subagent returns:**
- Themes (one section per theme)
- Quotes formatted as: *"quote"* — AccountName, $ARR ([source link](url))
- Volume summary (X tickets, Y feedback entries mentioning this)
- Bug vs. validation distinction (bugs listed separately)
- "No evidence found" note if databases came back empty

**Slack/roadmap subagent returns:**
- Relevant Slack threads with links
- Prior experiment learnings from the Growth Experiment Roadmap
- Product team context that might contradict or complicate the hypothesis
- "No prior discussion found" if searches came back empty

**Code subagent returns:**
- Implementation complexity estimate (low/medium/high with reasoning)
- Existing infrastructure (feature flags, experiment framework, tracking)
- Events already instrumented vs. needing to be added
- Open questions for eng

**Merge logic:** If feedback contradicts Slack/code context (e.g., customers want X but the team already decided against X), call it out explicitly in Supporting Evidence rather than hiding the contradiction. If one source returned nothing, note it as a data point, not a gap.

### Handling Missing or Sparse Data

Research won't always be clean. Here's how to handle common situations:

- **Mixpanel returns no data for the relevant events:** Extend the window to 60 or 90 days. If still nothing, the events may not exist yet — note this and flag instrumentation as a dependency.
- **No customer feedback found across all databases:** This is useful signal, not a failure. Frame it in the brief as: "No existing customer feedback on this topic — this experiment would be a validation opportunity." Set RICE Confidence to 50% (Low).
- **Slack searches return no discussions:** Note as "no prior internal discussion found" — the idea is greenfield.
- **A required connector is unavailable:** Proceed with what you have. Note the limitation in the brief (e.g., "Qualitative synthesis was limited — Notion connector was unavailable").
- **Baseline is unstable (recent spikes or drops):** Note the instability and consider extending the baseline window or flagging it as a risk in Experiment Design.

### 2a. Mixpanel Data (Baseline Metrics)

Read `shared-references/events.md` for the full Mixpanel event reference. Query Mixpanel to establish current baselines for the relevant funnel stage.

Run for the **last 30 days**:
1. **Segmentation query** on primary events — daily/weekly trend + total volume
2. **Funnel query** for the relevant conversion path — baseline conversion rate
3. **Any experiment-specific events** — use `Get-Events` with keyword search if the idea touches a specific feature

Use these numbers to set the goal metric baseline, calculate sample size and MDE estimates (80% power, α = 0.05, two-tailed), and inform the experiment design.

**Unit of analysis:** This varies by funnel stage and matters a lot. Activation and retention are typically measured at the **domain** (account/project) level — user-level dilutes the signal. Engagement metrics like report saves may be better measured as **event counts** (reports created vs. saved) rather than unique users. Match the unit the team actually makes decisions on. When in doubt, ask during Phase 1.

**Use real metric names:** Reference the actual Mixpanel event names (e.g., `[dbt] Activation Reached`, not "activation rate") throughout the brief so readers can find and verify the data themselves.

### 2b. Customer Feedback (Qualitative Signals)

Query the customer feedback Notion databases to find qualitative evidence for the **Supporting Evidence** section. See `shared-references/data-sources.md` for full schema and `shared-references/query-patterns.md` for ready-made SQL queries.

**Priority order** (query in this order; stop early if you have sufficient evidence):

1. **In-Product Feedback** — Highest signal. Direct customer voice tied to specific features. Filter by `Strategy (Zap)` for the relevant product area, or keyword search on `feature`.
2. **Support Tickets** — High signal when filtered by `Category` (snake_case values like `implementation`, `boards_reports`, `ingestion`). Always start with a category filter. Look for ticket volume and engagement depth (back-and-forth count) as signals of pain severity.
3. **NPS Comments** — Useful for broad sentiment. Use `LIKE` on `Comment` with 2-3 topic keywords. Best for "is there broader sentiment around this problem?"
4. **Win/Loss Notes** — Lower priority. Skip unless the experiment directly touches deal outcomes or competitive dynamics.

See `shared-references/config.md` for collection IDs.

**Sufficient evidence** means: at least 2 sources confirming the same theme, or 3+ distinct accounts (ideally $50K+ ARR) mentioning the problem, or a clear volume signal (e.g., 15+ support tickets in the category). If you hit that threshold after querying 2 databases, you can stop.

**Synthesis rules:**
- ICP accounts (ARR >$25K) get priority
- High urgency + negative sentiment = critical signal
- Repeated issues across multiple accounts = pattern worth calling out
- Every quote must include account name, ARR, and a link to the source Notion page

**Bug vs. validation test:** When citing feedback, ask: "Would this issue exist in a well-built implementation?" If yes, it's a bug — list it separately as context but don't frame it as experiment evidence. Only include feedback that validates the underlying user behavior or need. Examples: "save button is broken" = bug. "We want to save reports but the workflow takes too many clicks" = evidence. "We lose work when we close the tab" = evidence (behavior gap).

**Citation requirement:** Every customer quote, research reference, or bold claim must link to its source. Notion page URL for database entries, Slack thread link for discussions, Mixpanel query/dashboard link for data. If you can't cite a claim, soften it.

**Rate limiting**: Max 3-4 parallel Notion queries to avoid 429 errors.

### 2c. Slack Research

Search Slack for relevant discussions. Start with high-signal channels rather than broad keyword searches.

See `shared-references/config.md` for the full Slack channel list with signal types and when to check each.

**Search strategy:** 1-2 targeted keyword searches via `slack_search_public_and_private`, then read relevant threads with `slack_read_thread`. Cap at 3 searches — if the first 2 are empty, move on. That's useful signal too.

### 2d. Prior Experiments (Growth Experiment Roadmap)

Query the Growth Experiment Roadmap (see `shared-references/config.md` for collection ID) for related past or in-progress experiments:

- **Funnel Stage** matching the current experiment
- **Keywords** in `Name` or `Description`
- **Project Stage** = `Finished win` or `Finished fail` for completed experiments with learnings

If you find related experiments, read their briefs for learnings, baseline data, or design decisions. Reference them in Supporting Evidence.

### 2e. Code Research

If the experiment involves product code changes, browse `mixpanel/analytics` for:
- Relevant UI component or feature code
- Existing feature flags or experiment infrastructure
- Event tracking already in place vs. needing to be added
- Technical complexity signals

Keep this focused — implementation context, not a full code review.

---

## Phase 3: Draft the Brief

Generate the full brief following the template structure below. Every section should be substantive and grounded in the research. No placeholder text.

### Template Structure

```
## The Problem
What user or business problem are we solving? What data or observation motivated this?
(2-3 sentences. Reference specific Mixpanel data where possible.)

---

## Supporting Evidence
What data, past experiments, qualitative research, or competitive insights informed this experiment? Link to relevant dashboards, session replays, user interviews, or prior experiment docs.

**Customer feedback signals:**
- Summarize themes from In-Product Feedback, NPS, Support Tickets
- Include representative quotes with account name, ARR, and a link to the source record
- Exclude bug reports — those are bugs to fix, not experiment evidence
- If no feedback found: "No existing customer feedback on this topic — this experiment would be a validation opportunity."

**Quantitative signals:**
- Relevant Mixpanel data (conversion rates, drop-off points, trends) using actual event names
- Link to dashboards or include query parameters so readers can reproduce
- Specify the unit of analysis (domains, users, events) and why

**Other signals:**
- Slack discussions (with thread links), competitive intel from Win/Loss, prior experiments
- For any claim that references prior validation, include the specific source

---

## Should this be an experiment?
(Check the boxes that apply. If none apply, flag to the user — maybe it should be a direct ship.)
- [ ] We need to measure the impact with precision (a directional guess isn't enough)
- [ ] This change has meaningful downside risk if it doesn't work
- [ ] What we learn will determine or influence future product decisions
- [ ] We would not ship this change regardless of results

---

## Hypothesis
> If we [do X], then [Y will happen], because [Z reason].

---

## Metrics
**Goal metric** — the single primary metric. Use the actual Mixpanel event name, include the current baseline with date range and unit of analysis. Example: "`[dbt] Activation Reached` per domain, 30-day baseline: 4.7% of new signups (Jan 21 – Feb 20, 2026)."

**Supporting metrics to watch:**
(4-6 metrics, each with the Mixpanel event/property name and how it's measured)

**Guardrail metrics (must not regress):**
(2-3 guardrails with Mixpanel event name and current baseline)

Before finalizing metrics, validate: Does each metric directly measure the hypothesis outcome (not just correlate)? Is the baseline stable? Are there conflicts between supporting and guardrail metrics?

---

## Experiment Design
**Variant(s):** Describe control and treatment(s) in plain language.

**Randomization unit:** How are users bucketed? (user ID, device ID, session, account)

**Platform:** Which platforms are in scope?

**Audience:** Who is eligible? Targeting or segmentation criteria?

**Traffic split:** e.g., 50/50

**Minimum detectable effect:**

| Scenario | MDE | Baseline → Target | Relative lift | Users/arm | Runtime |
|---|---|---|---|---|---|
| Fast signal | Xpp | baseline% → target% | +Y% | ~N | ~T weeks |
| Realistic lift | Xpp | baseline% → target% | +Y% | ~N | ~T weeks |

Include assumptions (power, alpha, baseline rate, traffic volume).

**Sample size & runtime:** Based on current traffic volumes.

**Future variants (out of scope for now):** Other variations we may want to test later.

---

## Risks & Stakeholder Awareness
**Potential adverse effects:**
**Teams to notify:**

---

## Implementation
**Dependencies:**
**Launch date:**
**Event(s) to instrument:**
**Mixpanel report link:** *(add once live)*

---

## Decision Criteria
| Outcome | Decision |
|---|---|
| Primary metric lifts ≥ MDE, guardrails hold | Ship |
| Primary metric flat or ambiguous | Iterate or kill |
| Guardrail metric regresses | Stop immediately |

Add experiment-specific rows with actionable thresholds. Validate: are the thresholds realistic given the MDE and baseline?

### If This Works We Should…
- **If hypothesis is confirmed:**
- **If hypothesis is refuted:**
- **Dependent roadmap items or teams:**

---

## Launch Checklist
- [ ] Problem, Supporting Evidence, and Hypothesis sections are substantive and complete
- [ ] Aligned that this should be an experiment (not a direct ship)
- [ ] Experiment plan reviewed by PM + Design + Eng
- [ ] Support, stakeholders, and dependent teams notified
- [ ] Instrumentation reviewed and QA'd
- [ ] Experiment live in Mixpanel — link added above
- [ ] Results analysis complete and shared
- [ ] Code cleaned up (ship winner or remove experiment code)

---

## Results *(fill in post-experiment)*
**Outcome:**
**Why we think this happened:**
**Impact on guardrail / tradeoff metrics:**
**Learnings:**
**Next step:**
**Links:**
```

### RICE Estimation

After drafting, estimate the RICE score components based on your research:

- **Reach**: Use Mixpanel traffic data to estimate users/domains affected per month
- **Impact**: How significantly could this move the target metric? (3=Massive, 2=High, 1=Medium, 0.5=Low, 0.25=Minimal)
- **Confidence**: Calibrate based on evidence strength:
  - 100% (High) — quantitative data strongly supports the hypothesis AND 5+ accounts confirm the pain
  - 80% (Medium) — multiple sources confirm, mix of quantitative + qualitative
  - 50% (Low) — limited evidence, mostly intuition or 1-2 customer mentions
- **Effort**: Estimate person-weeks across PM, Design, and Eng based on code research. Note: eng will refine this during implementation planning.

Present these to the user as proposed estimates with your reasoning, and ask them to confirm or adjust before publishing.

---

## Phase 4: Confirm with User

Before publishing to Notion, present the user with:
1. The full draft brief
2. The proposed RICE values with reasoning
3. The proposed experiment name and description for the roadmap card

Ask: "Does this look good to publish, or do you want to adjust anything?"

---

## Phase 5: Publish to Notion

Create a new page in the Growth Experiment Roadmap. See `shared-references/config.md` for the collection ID, template ID, and PM user ID.

Set these properties:
- **Name**: Concise experiment name
- **Description**: 1-2 sentence summary
- **PM**: Tyler Goerzen (see config.md for user ID)
- **Project Stage**: `Just an idea`
- **Funnel Stage**: Based on classification
- **Reach**: Estimated number
- **Impact**: Selected tier (e.g., `2 - High`)
- **Confidence**: Selected tier (e.g., `80% - Medium`)
- **Effort**: Estimated person-weeks

After creating the page with the template, use `update-page` to replace the template content with the populated brief. Use Notion-flavored markdown — fetch `notion://docs/enhanced-markdown-spec` if you need to check syntax.

Share the Notion URL with the user when done.

---

## Quality Reference

See this brief for the quality bar: https://www.notion.so/mxpnl/Implementation-skill-in-onboarding-flow-313e0ba9256280b98671d499ceee99c4

---

## What's Next

After the brief is published to Notion, suggest relevant next steps:

- **Brief published, ready to launch** → "Once the experiment is live, I can analyze results." → `/analyze-experiment [experiment name]`
- **Brief needs more supporting evidence** → "Want me to pull more feedback on [area]?" → `/customer-feedback [topic]`
- **Hypothesis needs validation first** → "Want me to validate this hunch before committing to an experiment?" → `/hunch [hypothesis]`

## References

- `shared-references/config.md` — All Notion collection IDs, Mixpanel configuration, and user IDs
- `shared-references/events.md` — Mixpanel event reference
- `shared-references/data-sources.md` — Field names and schema details for the four customer feedback databases
- `shared-references/query-patterns.md` — Ready-made SQL queries for common feedback analyses
