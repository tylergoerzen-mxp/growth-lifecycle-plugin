# Data Sources Reference

Shared across all growth-lifecycle skills. Collection IDs, field names, and schema details.

> **Field names must match your Notion databases exactly.** If a query fails with a column error, re-fetch the schema with `Notion:notion-fetch → id: "collection://<collection-id>"`.

## Mixpanel

- **Project**: `[YOUR_MIXPANEL_PROJECT_ID]` (from config.md)
- **Workspace**: `[YOUR_MIXPANEL_WORKSPACE_ID]` (from config.md)
- Use `Get-Query-Schema` to understand available report types and query format before running queries.

## Notion Databases

### Growth Experiment Roadmap
- **Collection ID**: (from config.md)
- **Template ID**: (from config.md)
- **Purpose**: Experiment briefs, running experiments, results
- **Key fields**:
  - `Name` (title) — experiment name
  - `Description` (text) — 1-2 sentence summary
  - `PM` (person) — auto-assigned PM
  - `Project Stage` (select) — Just an idea, Running, Finished win, Finished fail
  - `Funnel Stage` (select) — Acquisition, Activation, Engagement, Retention, Monetization, Referral
  - `Reach` (number), `Impact` (select), `Confidence` (select), `Effort` (number) — RICE scoring

### Growth Research Backlog
- **Collection ID**: See `research-backlog-config.md` (populated after first creation)
- **Purpose**: Brainstorm opportunities and hunch validations
- **Schema**:
  - `Title` (title)
  - `Type` (select) — Opportunity, Hunch
  - `Status` (select) — New, In Progress, Validated, Parked, Became Experiment
  - `Funnel Area` (select) — Acquisition, Activation, Engagement, Retention, Monetization, Referral
  - `Source` (select) — Brainstorm, Hunch, Ad Hoc
  - `Linked Experiment` (relation to Growth Experiment Roadmap)
  - `Date Created` (date)

### In-Product Feedback
- **Collection ID**: (from config.md)
- **Weight**: Highest — direct customer voice
- **Key fields**:
  - `feedback` (text) — the actual feedback content
  - `feature` (text) — feature name
  - `Strategy (Zap)` (select) — strategy area mapping. **Customize values to match your taxonomy.**
  - `Urgency` (select) — High, Medium, Low
  - `Sentiment` (select) — Strongly Positive, Moderately Positive, Neutral, Moderately Negative, Strongly Negative, Mixed
  - `ICP` (checkbox) — use `"__YES__"` / `"__NO__"`
  - `Account Name` (text)
  - `Current ARR` (number, dollar format)
  - `Potential ARR` (number, dollar format)
  - `Request Type` (select) — New Feature, Improvement, Bug, Other
  - `Target Persona` (select) — customize to your personas
  - `Feedback Themes` (multi_select)
  - `Created time` (created_time, auto-set)

### NPS Comments
- **Collection ID**: (from config.md)
- **Weight**: Medium — sentiment signals
- **Key fields**:
  - `Score` (number) — NPS score 0-10; detractors are 0-6
  - `Comment` (text) — the NPS comment
  - `Account Name` (text)
  - `ARR` (number, dollar format)
  - `ICP` (checkbox) — use `"__YES__"` / `"__NO__"`
  - `Name` (title) — respondent identifier
  - `Project ID` (number)
  - `date:Created:start` (date) — use for date filtering
- **Note**: NO Category, Plan, or Strategy field. Use `LIKE` on `Comment` for topic filtering.

### Win/Loss Notes
- **Collection ID**: (from config.md)
- **Weight**: High for competitive questions
- **Key fields**:
  - `Outcome` (select) — Closed Won, Closed Lost, Closed No Decision
  - `Competition` (multi_select) — list your competitors here
  - `Lost To` (select) — which competitor won
  - `Loss Reason` (multi_select) — Lost To Competitor, Lacking Feature, Too Expensive, etc.
  - `Incumbent` (multi_select) — what the prospect used before
  - `Account Name` (text)
  - `Incremental ARR` (number, dollar format) — deal value
  - `Segment` (select) — your segment values
  - `Type` (select) — New, Renewal, Upsell, Downgrade, etc.
  - `Notes` (text) — detailed win/loss notes
  - `AI summary` (text) — may be null
  - `date:Date:start` (date)
  - `OppID` (title) — Salesforce opportunity ID

### Support Tickets
- **Collection ID**: (from config.md)
- **Weight**: Highest — direct customer voice
- **Key fields**:
  - `Category` (select) — **snake_case values**. Customize to match your categories.
  - `Subject` (text) — ticket subject line
  - `Message` (text) — ticket message content
  - `AI summary` (text) — may be null
  - `Account Name` (text)
  - `ARR` (number, dollar format)
  - `Num Back and Forths` (number) — higher = more complex issue
  - `Business Type` (select) — Sales, Selfserve, Free
  - `Plan Type` (select) — your plan types
  - `Region` (select) — NA, EMEA, APAC, LATAM, etc.
  - `date:Created:start` (date)
  - `userDefined:id` (title) — ticket ID
- **Note**: Category values are snake_case. NO Priority or Status field.

## Context Document
- **Page ID**: (from config.md)
- **Contains**: Product taxonomy, strategy areas, persona pain points, competitive context, synthesis rules
- **Size warning**: ~55KB — skip for focused queries where you already know the strategy area.

## Schema Discovery

Before querying, verify field names haven't changed:
```
Notion:notion-fetch → id: "collection://<collection-id>"
```

## Checkbox Fields

For checkbox/boolean fields: `"__YES__"` for checked, `"__NO__"` for unchecked.
