# Centralized Configuration

All hardcoded IDs and configuration for the growth-lifecycle skills plugin. Single source of truth — all skills reference this file instead of inlining IDs.

> **Setup required**: Replace all `[PLACEHOLDER]` values with your own IDs. See the README for instructions on finding these.

---

## Mixpanel

| Setting | Value | Last verified |
|---|---|---|
| Project ID | `[YOUR_MIXPANEL_PROJECT_ID]` | |
| Workspace ID | `[YOUR_MIXPANEL_WORKSPACE_ID]` | |

Use `Get-Query-Schema` to understand available report types and query format before running queries.

---

## Notion Databases

### Growth Experiment Roadmap

| Setting | Value | Last verified |
|---|---|---|
| Collection ID | `collection://[YOUR_ROADMAP_COLLECTION_ID]` | |
| Template ID | `[YOUR_ROADMAP_TEMPLATE_ID]` | |

- **Purpose**: Experiment briefs, running experiments, results
- **Key fields**: Name, Description, PM, Project Stage, Funnel Stage, Reach, Impact, Confidence, Effort

### Growth Research Backlog

| Setting | Value | Last verified |
|---|---|---|
| Collection ID | See `research-backlog-config.md` (populated after first creation) | N/A |

- **Purpose**: Brainstorm opportunities and hunch validations
- **Schema**: Title, Type, Status, Funnel Area, Source, Linked Experiment, Date Created

### In-Product Feedback

| Setting | Value | Last verified |
|---|---|---|
| Collection ID | `collection://[YOUR_IN_PRODUCT_FEEDBACK_COLLECTION_ID]` | |
| Notion URL | `[YOUR_IN_PRODUCT_FEEDBACK_URL]` | |

- **Weight**: Highest — direct customer voice

### NPS Comments

| Setting | Value | Last verified |
|---|---|---|
| Collection ID | `collection://[YOUR_NPS_COLLECTION_ID]` | |
| Notion URL | `[YOUR_NPS_URL]` | |

- **Weight**: Medium — sentiment signals
- **Note**: NO Category, Plan, or Strategy field. Use `LIKE` on `Comment` for topic filtering.

### Win/Loss Notes

| Setting | Value | Last verified |
|---|---|---|
| Collection ID | `collection://[YOUR_WIN_LOSS_COLLECTION_ID]` | |
| Notion URL | `[YOUR_WIN_LOSS_URL]` | |

- **Weight**: High for competitive questions

### Support Tickets

| Setting | Value | Last verified |
|---|---|---|
| Collection ID | `collection://[YOUR_SUPPORT_TICKETS_COLLECTION_ID]` | |
| Notion URL | `[YOUR_SUPPORT_TICKETS_URL]` | |

- **Weight**: Highest — direct customer voice
- **Note**: Category values are snake_case. NO Priority or Status field.

---

## Notion Pages

### Research Context Document

| Setting | Value | Last verified |
|---|---|---|
| Page ID | `[YOUR_RESEARCH_CONTEXT_PAGE_ID]` | |
| Notion URL | `[YOUR_RESEARCH_CONTEXT_URL]` | |

- **Contains**: Product taxonomy, strategy areas, persona pain points, competitive context, synthesis rules
- **Size warning**: ~55KB — skip for focused queries where you already know the strategy area.

### Quality Reference Brief

| Setting | Value | Last verified |
|---|---|---|
| Notion URL | `[YOUR_QUALITY_REFERENCE_BRIEF_URL]` | |

- **Purpose**: Example brief showing the quality bar for experiment-brief skill output.

---

## Notion User IDs

| Person | User ID | Role | Last verified |
|---|---|---|---|
| [Your Name] | `[YOUR_NOTION_USER_ID]` | PM — auto-assigned on experiment briefs | |

---

## Slack Channels

> These are **defaults for targeted search**. The agent should search by keyword first via `slack_search_public_and_private`, then check these channels for additional context.

### Growth & Strategy

| Channel | Signal type |
|---|---|
| `#[your-growth-team-channel]` | Strategic growth discussions, activation/retention analysis |
| `#[your-growth-ideas-channel]` | Experiment ideas from across the org |
| `#[your-shipped-channel]` | Launched features, prior art |

### Customer Voice

| Channel | Signal type |
|---|---|
| `#[your-customer-feedback-channel]` | In-product feedback |
| `#[your-support-scores-channel]` | CSAT scores on support tickets |

### Topic-Specific (search dynamically)

- `#proj-*` channels — active engineering projects, feasibility info, eng estimates
- Feature-specific channels for targeted feedback

---

## Runtime Config Files

These are created on first use by their respective skills and stored alongside this file:

| File | Created by | Purpose |
|---|---|---|
| `dashboard-config.md` | business-pulse | Saved Mixpanel dashboard preferences |
| `research-backlog-config.md` | brainstorm / hunch | Growth Research Backlog collection ID (after first creation) |
