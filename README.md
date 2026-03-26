# Growth Lifecycle Plugin for Claude Code

A set of Claude Code skills that turn your product analytics stack into an interactive growth research assistant. Ask questions in plain English — get data-backed answers from Mixpanel, Notion, and Slack.

## What's Included

Six skills that cover the full growth experiment lifecycle:

| Skill | Trigger | What it does |
|---|---|---|
| `/business-pulse` | "how's the business doing" | Weekly metrics snapshot with anomaly detection |
| `/brainstorm` | "find opportunities in [area]" | Funnel analysis + session replays + feedback synthesis → ranked opportunities |
| `/hunch` | "I think [belief]..." | Validates a hypothesis against data, feedback, Slack, and competitive research |
| `/experiment-brief` | "draft an experiment for [idea]" | Turns an idea into a research-backed experiment brief, publishes to Notion |
| `/analyze-experiment` | "how did [experiment] do" | Statistical analysis with confidence intervals, segment breakdowns, session replays |
| `/customer-feedback` | "what are customers saying about [topic]" | Queries 4 Notion feedback databases, synthesizes themes |

Skills chain together naturally: `/business-pulse` flags an anomaly → `/brainstorm` investigates → `/hunch` validates → `/experiment-brief` writes it up → `/analyze-experiment` reads the results.

## Prerequisites

- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) installed
- MCP servers configured for:
  - **Mixpanel** (required) — analytics queries, session replays, dashboards
  - **Notion** (required) — experiment roadmap, customer feedback databases
  - **Slack** (recommended) — internal context, incident awareness

## Setup

### 1. Install the skills

Clone this repo and symlink the skills into your Claude Code skills directory:

```bash
# Clone the repo
git clone https://github.com/[YOUR_USERNAME]/growth-lifecycle-plugin.git ~/growth-lifecycle-plugin

# Run the install script
cd ~/growth-lifecycle-plugin
chmod +x install.sh
./install.sh
```

Or manually copy:

```bash
# Copy skills
cp -r skills/* ~/.claude/skills/

# Copy shared references
cp -r shared-references ~/.claude/skills/shared-references
```

### 2. Configure your MCP servers

If you don't already have these MCP servers set up:

```bash
# Mixpanel
claude mcp add mixpanel --url [YOUR_MIXPANEL_MCP_URL]

# Notion
claude mcp add notion --url https://mcp.notion.com/mcp

# Slack (recommended)
claude mcp add slack --url [YOUR_SLACK_MCP_URL]
```

### 3. Fill in your config

Edit `~/.claude/skills/shared-references/config.md` and replace all `[PLACEHOLDER]` values:

**Mixpanel IDs:**
- Open your Mixpanel project → Settings → find your Project ID
- Your Workspace ID is in the URL when viewing reports: `mixpanel.com/project/[PROJECT_ID]/view/[WORKSPACE_ID]/...`

**Notion Collection IDs:**
- Open each Notion database → copy the URL
- To get the collection ID, use Claude Code: `Notion:notion-fetch → id: "[database_url]"` — the response will include the collection ID

**Notion User IDs:**
- In Claude Code: `Notion:notion-get-users` → find your user ID

**Slack Channels:**
- Replace the placeholder channel names with your team's actual channels

### 4. Customize your event reference

Edit `~/.claude/skills/shared-references/events.md` with your actual Mixpanel event names. The skills use these as a lookup table when building queries.

Tip: In Claude Code, run `Get-Events` with a keyword to discover your events, then populate the table.

### 5. Optional: Style guides

Some skills reference writing style guides at `~/.claude/styles/`. If you want the output to follow your team's writing conventions, create:
- `~/.claude/styles/ai-tropes.md` — words and patterns to avoid
- `~/.claude/styles/notion.md` — formatting preferences for Notion output

If these files don't exist, the skills still work fine — output just won't be style-filtered.

## Notion Database Setup

The skills expect these Notion databases to exist. You can use existing databases if the field names match, or create new ones.

### Required: Growth Experiment Roadmap
Fields: Name, Description, PM (person), Project Stage (select), Funnel Stage (select), Reach (number), Impact (select), Confidence (select), Effort (number)

### Required: Customer Feedback Databases (4)
See `shared-references/data-sources.md` for the full schema of each:
- **In-Product Feedback** — with fields: feedback, Strategy (Zap), Sentiment, Urgency, Account Name, ARR
- **NPS Comments** — with fields: Score, Comment, Account Name, ARR
- **Win/Loss Notes** — with fields: Outcome, Competition, Lost To, Notes, Incremental ARR
- **Support Tickets** — with fields: Category, Subject, Account Name, ARR, Num Back and Forths

### Created automatically: Growth Research Backlog
The `/brainstorm` and `/hunch` skills create this database on first use.

## Customization

### Adapting field names
If your Notion databases use different field names (e.g., `Revenue` instead of `ARR`), update both:
1. `shared-references/data-sources.md` — the schema reference
2. `shared-references/query-patterns.md` — the SQL templates

### Adapting to your product
The skills are written generically but a few spots in the SKILL.md files reference specific product concepts. Search for these and adapt:
- References to specific product code repos (in `experiment-brief`)
- Quality reference brief URL (in `experiment-brief`)
- PM name auto-assignment (in `experiment-brief`)

## File Structure

```
growth-lifecycle-plugin/
├── README.md
├── install.sh
├── skills/
│   ├── business-pulse/SKILL.md
│   ├── brainstorm/SKILL.md
│   ├── analyze-experiment/SKILL.md
│   ├── experiment-brief/SKILL.md
│   ├── customer-feedback/SKILL.md
│   └── hunch/SKILL.md
└── shared-references/
    ├── config.md              ← your IDs go here
    ├── data-sources.md        ← database schemas
    ├── events.md              ← your Mixpanel events
    ├── query-patterns.md      ← SQL templates
    ├── replay-pipeline.md     ← session replay analysis spec
    └── post-ship-monitor.md   ← post-ship monitoring spec
```
