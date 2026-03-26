---
name: customer-feedback
description: "Query and synthesize Mixpanel's qualitative customer feedback across four Notion databases: In-Product Feedback, NPS Comments, Win/Loss Notes, and Support Tickets. Use when the user asks about customer feedback, feature requests, NPS themes, competitive mentions, support issues, win/loss patterns, roadmap validation, or wants to explore what customers are saying about specific product areas. Triggers on: customer feedback, NPS, what are customers saying, win/loss, support tickets, competitive mentions, feedback about [feature], roadmap pressure test, voice of customer, product themes, churn reasons, feature requests, or any query about qualitative customer data."
---

# Customer Feedback Explorer

Research assistant for Mixpanel's Product, Design, and Engineering teams. Query and synthesize feedback from four Notion databases to identify themes, patterns, and insights.

## Connectors

Read `shared-references/config.md` for all Notion collection IDs and Mixpanel configuration.

- **Notion** (required) — queries across 4 customer feedback databases.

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

## Workflow

### 1) Load context and schemas

**For broad or exploratory queries**: Fetch the Research Context Doc first — it contains product taxonomy, strategy areas, persona definitions, competitive context, and synthesis rules:

```
Notion:notion-fetch → id: "2f8e0ba9256280fdb7d9ebe2dba5e5bb"
```

> **Context doc is ~55KB** — for focused queries where you already know the strategy area or account, skip this fetch and rely on the field mappings in `shared-references/data-sources.md` and `shared-references/config.md`.

**Always verify schemas** if a query fails or if you're unsure of field names:
```
Notion:notion-fetch → id: "collection://<collection-id>"
```

See `shared-references/data-sources.md` for collection IDs, verified field names, and schema details.

### 2) Determine which sources to query

| Question type | Sources to query |
|---|---|
| Feature feedback / product area | In-Product Feedback (primary), NPS, Support Tickets |
| Competitive intel | Win/Loss Notes (primary), NPS, In-Product Feedback |
| Churn / retention | NPS (primary), Win/Loss Notes |
| Support pain points | Support Tickets (primary), In-Product Feedback |
| Roadmap validation | All four sources |
| Specific account deep-dive | All four sources, filtered by account |

### 3) Query the databases

Use `Notion:notion-query-data-sources` with SQL against the collection IDs.

**Default date range**: If the user doesn't specify a time window, default to the **last 90 days**. Always include the date range in the Query Summary output so the user knows what was covered.

See `shared-references/query-patterns.md` for ready-made queries and filtering examples.

**Rate limiting**: Limit to **3-4 parallel Notion queries** max. If rate limited, wait briefly and retry.

Key fields to filter on across sources:
- **Strategy area**: `Strategy (Zap)` field on In-Product Feedback
  - Note: Has overlapping values — combine `Analysis` + `Analysis (Metrics & Breakdowns)`, `Data Pipelines & Cohort Sync` + `Data Pipelines`, `Monetization/SMB` + `Monetization / SMB`
  - `Other` is the largest bucket (~1,500 items); many items uncategorized
- **ICP status**: `ICP` checkbox (use `"__YES__"`) — prioritize high-ARR accounts
- **Urgency/Sentiment**: `Urgency`, `Sentiment` on In-Product; `Score` on NPS (not "NPS Score")
- **Date range**: `Created time` on In-Product; `date:Created:start` on NPS/Support; `date:Date:start` on Win/Loss
- **Product area**: `feature` (text) on In-Product; `Category` (snake_case) on Support Tickets
- **Complexity**: `Num Back and Forths` on Support Tickets (higher = more complex)

**Common pitfalls**:
- NPS has NO Category or Strategy field — use `LIKE` on `Comment` for topic filtering
- Support Ticket categories are snake_case (`session_replay` not `Session Replay`)
- Win/Loss competitor field is `Competition` (not `Competitors Mentioned`)
- Win/Loss deal value is `Incremental ARR` (not `ARR`)
- Always SELECT specific columns instead of `*` to reduce response size

### 4) Synthesize results

Apply these weighting rules:
- **In-Product Feedback & Support Tickets** → Direct customer voice (highest weight)
- **NPS Comments** → Sentiment signals (medium weight)
- **Win/Loss Notes** → Deal context & competitive intel (high weight for competitive questions)

Prioritize by:
1. ICP accounts (ARR >$25K) get slightly more weight
2. High urgency + negative sentiment = critical
3. Repeated issues across multiple accounts = pattern
4. Competitive mentions always flagged
5. Worsening sentiment over time for the same account = churn risk

Map every finding to a **Strategy area** using the `Strategy (Zap)` values (Analysis, Data Governance, Session Replay, UX Platform, Spark, Data Model & Integrations, Data Pipelines, Large Customers/Perf, Metric Trees, Monetization/SMB) or broader categories from the context doc when no direct field value applies.

When combining overlapping strategy categories, report them as unified:
- "Analysis" (combined from Analysis + Analysis Metrics & Breakdowns)
- "Data Pipelines" (combined from Data Pipelines & Cohort Sync + Data Pipelines)
- "Monetization/SMB" (combined from both variants)

### 5) Format output

```markdown
## Query Summary
What was searched, filters applied, sources queried, date range.

## Key Findings
Top 3-7 themes with supporting evidence. Each theme includes:
- Theme name mapped to Strategy area
- Number of mentions / affected accounts
- Representative quotes with account name and ARR

## Critical Issues
High-urgency items from high-ARR accounts requiring immediate attention.
Include churn risk flags for accounts with worsening sentiment over time.

## Competitive Intelligence
(If relevant) Mentions of Amplitude, PostHog, Heap, or other competitors.
Include deal-level detail from Win/Loss when available.

## Support Ticket Complexity
(If relevant) High back-and-forth tickets indicating systemic issues.

## Recommendations
Actionable next steps based on findings, prioritized as P0/P1/Strategic.
```

Always cite specific accounts with ARR when sharing quotes.

### 6) Write to file (optional)

If the user requests a written report, save as markdown to the working directory:
```
{working-directory}/feedback-{topic}-{YYYY-MM-DD}.md
```

## Example queries

- "Show me high-urgency feedback from ICP customers about Analysis features in January"
- "What are the top Session Replay themes from the last quarter?"
- "Pull quotes about Data Governance from enterprise accounts"
- "What are customers saying about Copilot/Spark?"
- "Find all competitive mentions in Win/Loss notes from Q4"
- "What support tickets had the most back-and-forth exchanges?"
- "Compare Analysis feedback across all sources this month"
- "Pressure test our roadmap against customer feedback"
- "Deep dive on Uber's feedback across all sources"
- "Which ICP accounts show worsening NPS scores over time?"

## What's Next

After presenting findings, suggest relevant next steps:

- **Clear theme with experiment potential** → "This feedback points to an opportunity. Want me to brainstorm experiments for [area]?" → `/brainstorm [area]`
- **Strong signal worth validating quantitatively** → "Want me to validate this with Mixpanel data?" → `/hunch [feedback theme as hypothesis]`
- **Competitive mentions surfaced** → "Want me to do a deeper competitive analysis?" (manual follow-up)
- **Churn risk identified** → "Want me to check the business pulse for related metric movement?" → `/business-pulse`

## References

- `shared-references/config.md` — All Notion collection IDs and Mixpanel configuration
- `shared-references/data-sources.md` — Verified field names, schema details, and known quirks
- `shared-references/query-patterns.md` — Ready-made SQL queries for common analyses

## MCP Setup

If Notion MCP calls fail, ensure it is connected:
1. In Claude Code: the Notion MCP should be configured in `.mcp.json` or via `claude mcp add notion --url https://mcp.notion.com/mcp`
2. Authenticate with OAuth when prompted
3. Restart Claude Code after connecting
