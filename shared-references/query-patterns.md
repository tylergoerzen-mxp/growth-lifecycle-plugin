# Query Patterns Reference

SQL queries use `Notion:notion-query-data-sources` with collection IDs as table names.

> **Field names must match your Notion databases.** If a query fails with a column error, re-fetch the schema with `Notion:notion-fetch`.

## Rate Limiting

Notion API rate limits at ~4-6 concurrent requests. **Limit parallel queries to 3-4 max.** If you hit a 429, wait briefly and retry.

## Basic Query Structure

```json
{
  "data": {
    "data_source_urls": ["collection://[YOUR_COLLECTION_ID]"],
    "query": "SELECT * FROM \"collection://[YOUR_COLLECTION_ID]\" LIMIT 10"
  }
}
```

---

## Growth Experiment Roadmap Queries

### Running experiments
```sql
SELECT "Name", "Description", "Funnel Stage", "PM", "Project Stage"
FROM "collection://[ROADMAP_ID]"
WHERE "Project Stage" = ?
```
params: ["In Experiment"]

### Experiments by funnel stage
```sql
SELECT "Name", "Description", "Project Stage", "Reach", "Impact", "Confidence", "Effort"
FROM "collection://[ROADMAP_ID]"
WHERE "Funnel Stage" = ?
ORDER BY "Reach" DESC
```
params: ["Activation"]

### Recently completed experiments
```sql
SELECT "Name", "Description", "Funnel Stage", "Project Stage"
FROM "collection://[ROADMAP_ID]"
WHERE "Project Stage" IN ('Finished win', 'Finished fail')
LIMIT 20
```

### Experiment by keyword
```sql
SELECT "Name", "Description", "Funnel Stage", "Project Stage"
FROM "collection://[ROADMAP_ID]"
WHERE "Name" LIKE ?
LIMIT 10
```
params: ["%onboarding%"]

---

## Growth Research Backlog Queries

> **Note**: Replace `[BACKLOG_ID]` with the actual ID from `research-backlog-config.md`.

### Opportunities by status
```sql
SELECT "Title", "Status", "Funnel Area", "Source", "Date Created"
FROM "collection://[BACKLOG_ID]"
WHERE "Type" = 'Opportunity' AND "Status" = ?
ORDER BY "Date Created" DESC
```
params: ["New"]

### Hunches by status
```sql
SELECT "Title", "Status", "Funnel Area", "Source", "Date Created"
FROM "collection://[BACKLOG_ID]"
WHERE "Type" = 'Hunch' AND "Status" = ?
ORDER BY "Date Created" DESC
```
params: ["Validated"]

---

## In-Product Feedback Queries

### Filter by Strategy Area
```sql
SELECT "feedback", "Account Name", "Current ARR", "Urgency", "Sentiment",
       "Request Type", "Target Persona", "Created time"
FROM "collection://[IN_PRODUCT_FEEDBACK_ID]"
WHERE "Strategy (Zap)" = ?
```
params: ["Analysis"]

### High-urgency ICP feedback
```sql
SELECT "Strategy (Zap)", "feedback", "Account Name", "Current ARR",
       "Urgency", "Sentiment", "Request Type", "Target Persona", "Created time"
FROM "collection://[IN_PRODUCT_FEEDBACK_ID]"
WHERE "Urgency" = ? AND "ICP" = ?
ORDER BY "Current ARR" DESC
LIMIT 20
```
params: ["High", "__YES__"]

### Feedback volume by Strategy Area
```sql
SELECT "Strategy (Zap)", COUNT(*) as count
FROM "collection://[IN_PRODUCT_FEEDBACK_ID]"
WHERE "Strategy (Zap)" IS NOT NULL
GROUP BY "Strategy (Zap)"
ORDER BY count DESC
```

### Keyword search on feedback
```sql
SELECT "feedback", "Account Name", "Current ARR", "Urgency", "Sentiment", "Created time"
FROM "collection://[IN_PRODUCT_FEEDBACK_ID]"
WHERE "feedback" LIKE ? OR "feature" LIKE ?
ORDER BY "Current ARR" DESC
LIMIT 20
```
params: ["%onboarding%", "%onboarding%"]

### Recent feedback (last N days)
```sql
SELECT "Sentiment", COUNT(*) as count
FROM "collection://[IN_PRODUCT_FEEDBACK_ID]"
WHERE "Created time" >= ?
GROUP BY "Sentiment"
ORDER BY count DESC
```
params: ["2026-03-17"]

---

## NPS Queries

### NPS detractors (score 0-6) with comments
```sql
SELECT "Name", "Score", "Comment", "Account Name", "ARR", "ICP",
       "date:Created:start"
FROM "collection://[NPS_ID]"
WHERE "Score" <= 6 AND "Comment" IS NOT NULL AND "Comment" != ''
ORDER BY "ARR" DESC
LIMIT 20
```

### NPS by topic (text search — NO Category field)
```sql
SELECT "Name", "Score", "Comment", "Account Name", "ARR"
FROM "collection://[NPS_ID]"
WHERE "Comment" LIKE '%[topic]%'
ORDER BY "ARR" DESC
```

### Recent NPS scores
```sql
SELECT "Score", COUNT(*) as count
FROM "collection://[NPS_ID]"
WHERE "date:Created:start" >= ?
GROUP BY "Score"
ORDER BY "Score" DESC
```
params: ["2026-03-17"]

---

## Win/Loss Queries

### Closed Lost by ARR
```sql
SELECT "Account Name", "Outcome", "Competition", "Lost To", "Loss Reason",
       "Incremental ARR", "Segment", "Notes", "AI summary", "date:Date:start"
FROM "collection://[WIN_LOSS_ID]"
WHERE "Outcome" = ?
ORDER BY "Incremental ARR" DESC
LIMIT 20
```
params: ["Closed Lost"]

### Competitive mentions
```sql
SELECT "Account Name", "Outcome", "Competition", "Lost To", "Incremental ARR",
       "Notes", "date:Date:start"
FROM "collection://[WIN_LOSS_ID]"
WHERE "Competition" IS NOT NULL AND "Competition" != '[]'
ORDER BY "Incremental ARR" DESC
LIMIT 20
```

### Lost to specific competitor
```sql
SELECT "Account Name", "Incremental ARR", "Loss Reason", "Notes", "date:Date:start"
FROM "collection://[WIN_LOSS_ID]"
WHERE "Lost To" = ?
ORDER BY "Incremental ARR" DESC
```
params: ["[Competitor Name]"]

---

## Support Ticket Queries

### Tickets by category (snake_case values)
```sql
SELECT "userDefined:id", "Subject", "Account Name", "ARR",
       "Num Back and Forths", "AI summary", "date:Created:start"
FROM "collection://[SUPPORT_TICKETS_ID]"
WHERE "Category" = ?
ORDER BY "Num Back and Forths" DESC
LIMIT 20
```
params: ["[category_name]"]

### Category volume breakdown
```sql
SELECT "Category", COUNT(*) as count
FROM "collection://[SUPPORT_TICKETS_ID]"
WHERE "Category" IS NOT NULL
GROUP BY "Category"
ORDER BY count DESC
```

### Recent tickets (last N days)
```sql
SELECT "Category", COUNT(*) as count
FROM "collection://[SUPPORT_TICKETS_ID]"
WHERE "date:Created:start" >= ?
GROUP BY "Category"
ORDER BY count DESC
```
params: ["2026-03-17"]

### High back-and-forth tickets
```sql
SELECT "userDefined:id", "Category", "Subject", "Account Name", "ARR",
       "Num Back and Forths", "AI summary", "date:Created:start"
FROM "collection://[SUPPORT_TICKETS_ID]"
WHERE "Num Back and Forths" > 5
ORDER BY "Num Back and Forths" DESC
LIMIT 15
```

---

## Cross-Source Query Pattern

Query each source separately, then synthesize:

```sql
-- In-Product Feedback
SELECT "feedback", "Account Name", "Current ARR", "Urgency", "Sentiment"
FROM "collection://[IN_PRODUCT_FEEDBACK_ID]"
WHERE "Strategy (Zap)" = '[Area]'

-- NPS (text search — no Category field)
SELECT "Score", "Comment", "Account Name", "ARR"
FROM "collection://[NPS_ID]"
WHERE "Comment" LIKE '%[topic]%'

-- Win/Loss (text search in Notes)
SELECT "Account Name", "Outcome", "Incremental ARR", "Notes"
FROM "collection://[WIN_LOSS_ID]"
WHERE "Notes" LIKE '%[topic]%'

-- Support Tickets (snake_case category)
SELECT "Subject", "Account Name", "ARR", "Num Back and Forths", "AI summary"
FROM "collection://[SUPPORT_TICKETS_ID]"
WHERE "Category" = '[category_name]'
```

## Parameter Patterns

Use parameterized queries:
```json
{
  "data": {
    "data_source_urls": ["collection://[YOUR_COLLECTION_ID]"],
    "query": "SELECT * FROM \"collection://[YOUR_COLLECTION_ID]\" WHERE \"Strategy (Zap)\" = ? AND \"Urgency\" = ?",
    "params": ["Analysis", "High"]
  }
}
```

## Tips

- Always SELECT specific columns instead of `*` to reduce response size
- Use `LIKE` with `%` wildcards for text search (case-sensitive)
- Query each data source separately, then merge in synthesis
- NPS has NO Category field — use LIKE on "Comment"
- Support ticket categories are snake_case
- Checkbox fields use `"__YES__"` / `"__NO__"`
