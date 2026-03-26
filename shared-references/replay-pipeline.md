# Session Replay Pipeline

Shared specification for analyzing user session replays across growth-lifecycle skills. `Get-User-Replays-Data` requires distinct_ids or replay_ids, so the pipeline is always: **find users → sample → fetch → analyze**.

---

## Step 1: Find Target Users

Run a Mixpanel query to identify users in the target cohort. Break down by `$distinct_id` to get individual user IDs.

**Common cohort definitions:**

| Use Case | How to Find Users |
|---|---|
| Funnel dropoffs | Insights query: users who did Step N but NOT Step N+1 within the conversion window |
| Experiment treatment group | Insights query: users where the variant property = treatment value |
| Experiment control group | Insights query: users where the variant property = control value |
| Segment-specific behavior | Insights query with segment filters (plan type, platform, etc.) |
| Feature users | Insights query for users who performed a specific event |

Use `Run-Query` with report type `insights`, broken down by `$distinct_id`. Filter to the relevant date range.

---

## Step 2: Sample

- **Target cohort**: Pick **8-10 distinct_ids**
- **Comparison cohort**: Pick **3 distinct_ids** (converters, control group, etc.)
- Full replay coverage means nearly all users should have data — budget for minimal misses
- **Prioritize recent sessions** (within last 7 days) for relevance
- If investigating a specific segment, ensure the sample represents that segment
- Don't cherry-pick — take the first N that meet the criteria

---

## Step 3: Fetch Replays

Call `Get-User-Replays-Data` for each distinct_id:

```
Mixpanel: Get-User-Replays-Data
  distinct_id: [user_id]
  from_date: [start of relevant period]
  to_date: [end of relevant period]
```

**Handling empty results**: If a distinct_id returns no replay data, skip and move to the next one. Don't retry.

**Batch option**: If you have specific replay_ids (from a previous query or from the user), you can fetch up to 20 replay_ids at once.

**Event properties**: Optionally request specific event properties for richer context (e.g., page URL, error messages, button labels).

---

## Step 4: Analyze Patterns

Look for these behavioral signals in the event streams:

### Signals to Watch

| Signal | What to Look For | Why It Matters |
|---|---|---|
| **Hesitation** | Time gap >30 seconds between events, especially before a key action | User is uncertain, confused, or evaluating |
| **Confusion / Retries** | Same event repeated 3+ times, back-and-forth navigation between pages | User can't figure out how to do what they want |
| **Errors** | Error events, failed API calls, form validation failures | Something broke or the user made a mistake the UI didn't prevent |
| **Dead ends** | Navigation to unexpected pages, search queries, help/docs visits | User couldn't find what they needed through normal navigation |
| **Dropoff context** | Last 3-5 events before session end or funnel exit | What was the user doing right before they gave up? |
| **Rage indicators** | Rapid repeated clicks on the same element, fast page changes | Frustration signal |
| **Success patterns** | Events that appear in converting sessions but not in dropping sessions | What do successful users do differently? |

### Analysis Method

1. For each replay in the target cohort, note:
   - Total session duration
   - Key events and their timestamps
   - Any signals from the table above
   - The last action before dropoff (if applicable)

2. For each replay in the comparison cohort, note the same.

3. Compare:
   - Which signals appear frequently in the target cohort but not the comparison?
   - Is there a common sequence of events that precedes the problem?
   - What do comparison users do that target users don't?

---

## Step 5: Synthesize Replay Findings

**Quantify patterns**: "6 of 8 dropoff users hesitated >30s at the data connection step" is stronger than "users seemed confused."

**Structure the output:**
```markdown
### Replay Analysis Summary
- **Target cohort**: [N] replays analyzed ([description of cohort])
- **Comparison cohort**: [N] replays analyzed ([description])

### Key Patterns
1. [Pattern name]: [Frequency] of target users showed this behavior. [Description of what happened.] Comparison cohort: [how they differed].
2. [Pattern name]: ...

### Notable Individual Sessions
- [distinct_id or anonymized label]: [Brief description of particularly illustrative session]

### Interpretation
[1-2 sentences on what the replay evidence suggests. Frame as hypothesis, not conclusion.]
```

**Important**: Replays show correlation, not causation. Always pair replay findings with quantitative data. Don't draw causal conclusions from 8 replays alone.

---

## Usage by Skill

### Brainstorm
- **Goal**: Understand WHY users drop off at identified funnel steps
- **Target cohort**: Users who dropped off at the biggest dropoff step
- **Comparison**: Users who converted through that step
- **Focus**: Hesitation, confusion, dead ends at the specific step

### Hunch
- **Goal**: Find behavioral evidence supporting or contradicting the hunch
- **Target cohort**: Users matching the hunch's assumed segment/behavior
- **Comparison**: Users NOT matching (or a general population sample)
- **Focus**: Whatever the testable prediction says to look for

### Analyze Experiment
- **Goal**: Understand WHY treatment outperformed or underperformed control
- **Target cohort**: Treatment group users
- **Comparison**: Control group users
- **Focus**: Behavioral differences between groups, especially around the changed experience

---

## Constraints

- Max **20 replay_ids** per `Get-User-Replays-Data` call
- Replay data returns **event streams, not video** — you're analyzing sequences of events with timestamps
- Replay analysis is **qualitative** — always pair with quantitative data from Run-Query
- Don't over-index on a single replay; look for patterns across **multiple sessions**
- If replays for the target cohort show no clear patterns, say so — "no distinguishing behavioral pattern found in replays" is a valid finding
