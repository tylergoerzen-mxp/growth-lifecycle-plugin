---
name: analyze-experiment
description: "Analyze the results of a completed (or running) growth experiment by comparing the experiment brief to actual Mixpanel data, investigating root causes via session replays, and checking for external confounds. Use this skill when the user says 'analyze [experiment]', 'how did [experiment] do', 'experiment results for...', 'what happened with [experiment]', 'analyze the results', 'experiment analysis', 'did [experiment] work', or any request to evaluate an experiment's outcome."
---

# Analyze Experiment

Compare an experiment brief to actual results. Run deep quantitative analysis, segment breakdowns, session replay investigation, and external factor checks. Produce a clear verdict (Ship / Iterate / Kill) with evidence.

## Connectors

Read `shared-references/config.md` for all Notion collection IDs and Mixpanel configuration.

- **Mixpanel** (required) — Uses Run-Query (insights, funnels, retention), Get-User-Replays-Data, Get-Events, Get-Property-Names, Get-Query-Schema.
- **Notion** (required) — Growth Experiment Roadmap for reading briefs and updating results.
- **Slack** (recommended) — incident context, results posting.
- **Web Search/Fetch** (recommended) — external factor investigation.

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

Five phases: **Load → Measure → Investigate → Synthesize → Publish**. Lead with the verdict, not the methodology.

---

## Phase 1: Load

### Find the Experiment

If the user provides a Notion link, fetch directly. If they provide an experiment name, query the Roadmap (see `shared-references/config.md` for the collection ID):

```sql
SELECT *
FROM "collection://[ROADMAP_ID]"
WHERE "Name" LIKE '%[experiment name]%'
LIMIT 5
```

If multiple results, show them and ask the user to pick.

### Extract the Brief

Read the full experiment brief page. Extract:

| Field | Why it's needed |
|---|---|
| **Goal metric** | Event name, baseline, unit of analysis — what we're measuring |
| **Supporting metrics** | Secondary metrics to check for broader impact |
| **Guardrail metrics** | Must not regress — these are pass/fail |
| **MDE table** | Expected lift scenarios + required sample sizes |
| **Decision criteria** | What outcome = ship/iterate/kill |
| **Hypothesis** | The if/then/because statement |
| **Experiment design** | Variants, randomization unit, audience, traffic split, platform |
| **Dates** | Start date, end date (or "still running") |

If any critical field is missing, tell the user what's missing and ask. Don't guess at metric definitions.

### Discover the Variant Property

Try these in order — stop as soon as you have the answer:

1. **Check the brief first.** The experiment design section often names the variant property directly, or the Mixpanel report link may reference it.
2. **Ask the user.** If the brief doesn't specify: "What Mixpanel property identifies the experiment variants? (e.g., `experiment_group`, `variant`, `[experiment_name]_variant`)"
3. **Search as a last resort.** Only if the user doesn't know: use `Get-Property-Names` and search for keywords like "variant", "experiment", "group", "test", or the experiment name.

---

## Phase 2: Measure

Launch 3 parallel subagents once the brief is loaded and the variant property is known. Each returns its findings directly — do not write intermediate files.

### Parallelization Strategy

```
Subagent 1: Primary metric analysis (2a)
Subagent 2: Supporting + guardrail metrics (2b)
Subagent 3: Segment analysis (2c)
```

### 2a. Primary Metric + Statistical Validation (Subagent 1)

Run the goal metric query from the brief, segmented by experiment variant.

#### Step 1: Pull Raw Numbers

1. Use `Run-Query` with the appropriate report type:
   - Insights for event counts/rates
   - Funnels for conversion rates
   - Retention for retention rates
2. Segment by the variant property (treatment vs control)
3. Record: treatment rate (p₁), control rate (p₂), treatment sample size (n₁), control sample size (n₂)

#### Step 2: Sample Ratio Mismatch (SRM) Check

Compare n₁ and n₂. If the ratio deviates from the expected traffic split by more than 10% (e.g., a 50/50 split but one arm has >55% of users), flag prominently:

> ⚠️ **Sample Ratio Mismatch detected.** Expected ~50/50 split but observed [X]% / [Y]%. This suggests a bucketing bug, biased assignment, or bot traffic affecting one variant. **Do not trust these results until the cause is identified.**

#### Step 3: Sample Size Adequacy

Compare actual sample sizes to the minimum required for the experiment's stated MDE (from the brief's MDE table).

**Quick formula for proportions** (80% power, 5% two-tailed significance):

```
n_required per arm ≈ 16 × p̄(1 - p̄) / (MDE)²
```

where `p̄` = average of treatment and control rates, and `MDE` = the minimum detectable effect in absolute terms (e.g., 0.02 for a 2pp lift).

This is a simplified approximation. For reference, here's a lookup table for common baseline rates at 80% power / 5% significance:

| Baseline rate | 1pp MDE | 2pp MDE | 5pp MDE |
|---|---|---|---|
| 5% | ~3,000/arm | ~750/arm | ~120/arm |
| 10% | ~5,700/arm | ~1,400/arm | ~230/arm |
| 20% | ~10,200/arm | ~2,500/arm | ~400/arm |
| 50% | ~15,900/arm | ~4,000/arm | ~640/arm |

If actual sample size < required sample size:

> ⚠️ **Experiment has not reached minimum sample size.** Need ~[N]/arm for [MDE]pp MDE, currently at [actual]/arm ([X]% of required). Results below are directional only — do not make ship/kill decisions.

#### Step 4: Confidence Interval

Calculate the 95% confidence interval for the observed absolute lift (difference in proportions):

```
observed_lift = p₁ - p₂
standard_error = √( p₁(1-p₁)/n₁ + p₂(1-p₂)/n₂ )
CI = observed_lift ± 1.96 × standard_error
```

**How to interpret**: If the CI includes zero, the result is **not statistically significant** — we can't confidently say the treatment had an effect. If the entire CI is above zero, the treatment won. If the entire CI is below zero, the treatment lost.

#### Step 5: Sequential Testing Warning

If the experiment is still running (end date hasn't passed, or Project Stage is not "Finished"):

> ⚠️ **Peeking warning.** This experiment is still in progress (planned end: [date]). Checking results before the planned end date inflates false positive rates — the confidence interval below is likely narrower than it should be. Consider waiting until [planned end date] before making a decision.

#### Step 6: Classify the Result

Based on the CI, sample size, and experiment status, assign one of these categories:

| Category | Criteria | What it means in plain English |
|---|---|---|
| **Statistically significant win** | CI entirely above zero, sample size adequate, experiment complete | The treatment works. The lift is real, not random noise. |
| **Statistically significant loss** | CI entirely below zero, sample size adequate, experiment complete | The treatment made things worse. Kill it. |
| **Not significant — likely underpowered** | CI includes zero, sample size below minimum required | We don't have enough data to tell. The experiment needs more time or traffic. |
| **Not significant — true null** | CI includes zero, sample size is adequate | The treatment probably doesn't have a meaningful effect. Consider killing or iterating. |
| **Directional signal only** | Experiment still running, OR sample size is marginal (50-99% of required) | There's a trend, but it's too early to commit. Wait for more data. |

#### Step 7: Compare to MDE

Calculate observed lift (absolute and relative) and compare to MDE table from the brief:
- Which scenario does the observed result match? (Fast signal, Realistic lift, etc.)
- Is the observed lift within, above, or below the MDE range?

**Return:**
- Goal metric: treatment value, control value, absolute lift, relative lift
- Sample sizes: actual vs required, adequacy status
- SRM check: pass/fail with ratio
- 95% confidence interval for the lift (with plain-English interpretation)
- Result category (from the table above)
- MDE comparison: which scenario matches
- Duration vs planned runtime
- Any warnings (peeking, underpowered, SRM)

### 2b. Supporting + Guardrail Metrics (Subagent 2)

For each **supporting metric** in the brief:
- Run the query segmented by variant
- Note direction of movement and magnitude
- Flag if it moved opposite to expectations

For each **guardrail metric** in the brief:
- Run the query segmented by variant
- Calculate the relative change: `(treatment - control) / control`
- **Flag any regression >5% relative**, even if the primary metric won — this is a hard gate
- Guardrails are non-negotiable. A winning primary metric with a regressed guardrail = **do not ship**

**Default guardrails by experiment type** (use these if the brief doesn't specify guardrails):

| Experiment targets | Check these guardrails |
|---|---|
| Activation | Retention (weekly), revenue metrics |
| Conversion / signup | Activation quality (do converted users actually activate?) |
| Engagement | Support ticket volume, error rates |
| Monetization | Activation rate, engagement metrics |

**Return:**
- Table of supporting metrics with treatment/control/lift
- Table of guardrail metrics with treatment/control/relative change/pass or fail status
- Any guardrail regression >5% flagged with: "⚠️ Guardrail regression: [metric] dropped [X]% in treatment. This blocks shipping regardless of primary metric performance."

### 2c. Segment Analysis (Subagent 3)

Break down the primary metric by key segments:
- Plan type (free, growth, enterprise)
- Platform (web, mobile)
- Geography/region
- User tenure (new vs existing, or first 7 days vs established)
- Account size (if relevant)

Look for **heterogeneous treatment effects**: does the experiment work for some segments but not others?

If a segment shows a dramatically different result (e.g., the experiment works for free tier but not growth tier), flag it prominently — this changes the ship decision.

**Return:**
- Primary metric broken down by each segment
- Segments where the experiment performed best/worst
- Any segment where treatment UNDERPERFORMED control

---

## Phase 3: Investigate

**Run this phase if ANY of these concrete triggers fire:**
- **Unexpected lift magnitude**: Observed lift is >2x or <0.5x the predicted MDE from the brief (results that seem too good or too weak compared to expectations deserve scrutiny)
- **Guardrail regression**: Any guardrail metric regressed >5% relative
- **Sample ratio mismatch (SRM)**: The ratio of users between variants deviates >10% from the expected traffic split (e.g., 55/45 on a planned 50/50 split — this suggests a bucketing bug)
- **Unusually wide CI**: The confidence interval spans more than 4x the MDE (suggests high variance or data quality issues)
- **Segments diverge**: Any segment shows the opposite direction from the overall result
- **The user asks for deeper investigation**

### Session Replay Analysis

Compare behavioral patterns between treatment and control:

1. Find distinct_ids from the treatment group AND control group via Mixpanel query
2. Sample 5-8 from each group
3. Fetch replays via `Get-User-Replays-Data`
4. Compare:
   - Do treatment users navigate differently?
   - Evidence of confusion in treatment group?
   - What do treatment users who converted do vs those who didn't?
   - Unexpected interaction patterns?

See `shared-references/replay-pipeline.md` for the full pipeline spec.

### External Confound Check

1. **Competitor activity**: Web search for launches or changes during the experiment window
2. **Traffic patterns**: Run total events query for experiment period vs prior period. Any unusual volume?
3. **Internal incidents**: Search Slack (#shipped, #smb-growth-team) for outages, product changes, or other experiments that could interact
4. **Simultaneous experiments**: Check the Roadmap for other experiments running during the same period with overlapping audiences

### Assumption Validation

- Was the baseline rate accurate? Compare brief's assumed baseline to actual control group rate.
- Was traffic volume what was expected? Compare actual users per arm to MDE table assumptions.
- Did the experiment run long enough? Compare actual runtime to planned runtime.
- Any novelty effect concerns? Check if treatment effect changed over time (early period vs late period).

---

## Phase 4: Synthesize

Apply the decision criteria from the brief, informed by the statistical validation from Phase 2.

### Confidence Label

Before writing the verdict, determine the overall confidence level of this analysis:

| Label | Criteria | What it means |
|---|---|---|
| **High confidence** | Adequate sample size, statistically significant result, no confounds or SRM, experiment complete | You can trust this result and act on it. |
| **Medium confidence** | One of: marginal sample size (50-99% of required), experiment still running, or a minor confound identified | Directionally useful, but there's meaningful uncertainty. Proceed with caution. |
| **Low confidence** | Two or more issues: small sample (<50% of required), peeking, SRM detected, confounds, or data quality problems | Do not make ship/kill decisions. Investigate further or wait for more data. |

This label appears at the top of the output, before everything else.

### Verdict

The verdict must be consistent with the statistical result category from Phase 2a:

- **Ship** — statistically significant win, guardrails hold, high or medium confidence
- **Iterate** — directional signal but not statistically significant, or segment analysis suggests a targeting refinement
- **Kill** — statistically significant loss, OR not significant with adequate sample (true null), OR guardrails regressed >5%
- **Wait** — experiment underpowered or still running, no decision can be made yet

**A non-significant result with inadequate sample is NOT a kill** — it's a "wait" or "extend." This distinction matters.

### Output Structure

```markdown
## Analysis Confidence: [High / Medium / Low]
[One sentence explaining why this confidence level. E.g., "High confidence: experiment reached 120% of required sample size, result is statistically significant, no confounds identified." or "Low confidence: experiment is still running and has reached only 40% of required sample size."]

## How to Read This Analysis
> The **confidence interval** is the range where the true lift most likely falls. If it includes zero, we can't confidently say the treatment had an effect. The **result category** (significant win, true null, etc.) combines the CI with sample size to give you a plain-English interpretation.

## Verdict
[One sentence. "Ship: activation rate lifted 2.3pp (4.1% → 6.4%, 95% CI: [+1.1pp, +3.5pp], vs 1.5pp MDE), all guardrails held." or "Wait: experiment has reached only 60% of required sample size. Current trend is positive (+1.2pp) but the confidence interval includes zero (95% CI: [-0.3pp, +2.7pp]). Recommend extending for 2 more weeks."]

## Statistical Summary
| Measure | Value |
|---|---|
| Result category | [Statistically significant win / loss / Not significant — underpowered / Not significant — true null / Directional signal only] |
| Treatment rate | [X]% (n = [N]) |
| Control rate | [X]% (n = [N]) |
| Observed lift | [X]pp absolute ([Y]% relative) |
| 95% confidence interval | [[lower]pp, [upper]pp] |
| Sample size required (per arm) | ~[N] for [MDE]pp MDE |
| Sample size actual (per arm) | [N] treatment / [N] control |
| Sample size adequacy | [X]% of required — [Adequate / Marginal / Insufficient] |
| SRM check | [Pass / ⚠️ Fail — [ratio]] |
| Planned runtime | [X] weeks |
| Actual runtime | [X] weeks |

## Why We Think This Happened
[Causal hypothesis grounded in investigation. Reference replay patterns, segment differences, or external factors. Not a restatement of the numbers.]

## Goal Metric
[Treatment value, control value, observed lift (absolute + relative), confidence interval, MDE comparison. Include the actual Mixpanel event name.]

## Supporting Metrics
| Metric | Treatment | Control | Lift | Expected Direction | Actual |
|---|---|---|---|---|---|
| [event name] | [value] | [value] | [lift] | ↑ | ↑ ✓ / ↓ ⚠️ |

## Guardrail Check
| Guardrail | Treatment | Control | Relative Change | Status |
|---|---|---|---|---|
| [event name] | [value] | [value] | [+/-X]% | ✅ Passed / ❌ Regressed [X]% |

## Segment Insights
[Where the experiment worked best/worst. Why it matters for the ship decision.]

## Learnings
[What we now know that we didn't before. Genuinely useful for future experiments, not platitudes.]

## Next Steps
[Specific and actionable:]
- Ship: "Ship to 100%. Monitor [guardrail] for 4 weeks."
- Iterate: "Run follow-up targeting [segment]. Revised hypothesis: [...]"
- Kill: "Consider [alternative approach] based on [investigation finding]."
- Wait: "Extend experiment for [X] more weeks to reach adequate sample size. Re-analyze after [date]."
```

---

## Phase 5: Publish

### Update Notion

1. Fetch the experiment's Notion page
2. Fill in the **Results** section of the brief with the analysis from Phase 4
3. Update **Project Stage** to `Finished win` or `Finished fail`

### Slack Summary (optional)

If the user approves, post a summary to Slack. Ask which channel — suggest `#smb-growth-team`.

Format for Slack:
```
🧪 Experiment Results: [Experiment Name]
Confidence: [High/Medium/Low]
Verdict: [Ship/Iterate/Kill/Wait]
Goal metric: [event name] lifted [X]pp ([baseline]% → [result]%, 95% CI: [lower, upper]), MDE was [Y]pp
Result: [Statistically significant win / loss / not significant / directional only]
Guardrails: [all passed / X regressed [Y]%]
TL;DR: [one sentence on why]
Full brief: [Notion link]
```

### Post-Ship Monitoring (if shipping)

If the verdict is "Ship" and the user agrees, offer to create a scheduled monitoring task:

Use `mcp__scheduled-tasks__create_scheduled_task` to set up a weekly check for 4 weeks:
- Re-query the goal metric and guardrails from the brief
- Compare to the experiment's measured baseline and observed lift
- Post status update to Slack: holding / regressing / improving
- If regression detected (>50% of lift lost), flag loudly

---

## Edge Cases

- **Experiment still running**: Apply the sequential testing warning from Phase 2a Step 5. Set confidence to Medium or Low depending on sample size adequacy. The verdict should be "Wait" unless the result is overwhelmingly significant (CI doesn't come close to zero) with adequate sample size.
- **Can't find the experiment**: Ask for the Notion link directly.
- **Brief is incomplete**: Flag what's missing. Proceed with what's available, note limitations.
- **No variant property found**: Can't proceed without it. Ask the user.
- **Results are completely flat**: Valid finding. Focus on why: was the treatment too subtle? Wrong audience? Did replays show users didn't even notice the change?
- **Results contradict all expectations**: Don't dismiss. Investigate hard — the most surprising results often teach the most.

## Writing Style

- Read `~/.claude/styles/ai-tropes.md` before writing
- Lead with the confidence label, then the verdict. First two lines of output should be confidence and the ship/iterate/kill/wait decision.
- Be precise: "2.3pp lift (4.1% → 6.4%, 95% CI: [+1.1pp, +3.5pp])" not "meaningful improvement"
- Always include the confidence interval alongside any lift claim
- Causal analysis should be genuinely analytical: "Session replays show treatment users found the CTA 3 seconds faster on average" not "the treatment was more intuitive"
- Guardrails are hard gates: any regression >5% relative blocks shipping, period. No "slight concern."
- When the CI includes zero, say so plainly: "The confidence interval includes zero, meaning this result could be due to random chance."
- Never describe a non-significant result as a "win" or "loss" — use "directional trend" or "no detectable effect"

## What's Next

After delivering the verdict, suggest relevant next steps:

- **Ship verdict** → "Want me to set up post-ship monitoring?" (uses the Post-Ship Monitoring flow in Phase 5)
- **Iterate verdict** → "Want me to draft a follow-up experiment brief?" → `/experiment-brief [iteration idea]`
- **Kill verdict** → "Want me to brainstorm alternative approaches for [funnel area]?" → `/brainstorm [area]`
- **Wait verdict** → "I'll check back when the experiment has more data. Want me to set a reminder?"
- **Surprising segment insight** → "Want me to validate a hunch about [segment finding]?" → `/hunch [segment observation]`

## References

- `shared-references/config.md` — All Notion collection IDs and Mixpanel configuration
- `shared-references/events.md` — Mixpanel event reference
- `shared-references/data-sources.md` — Notion database schemas
- `shared-references/query-patterns.md` — SQL query patterns
- `shared-references/replay-pipeline.md` — Session replay analysis pipeline
