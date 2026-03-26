#!/bin/bash
# Install growth-lifecycle-plugin skills into Claude Code

SKILLS_DIR="$HOME/.claude/skills"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "Installing growth-lifecycle-plugin..."

# Create skills directory if it doesn't exist
mkdir -p "$SKILLS_DIR"

# Copy each skill
for skill_dir in "$SCRIPT_DIR"/skills/*/; do
    skill_name=$(basename "$skill_dir")
    mkdir -p "$SKILLS_DIR/$skill_name"
    cp "$skill_dir/SKILL.md" "$SKILLS_DIR/$skill_name/SKILL.md"
    echo "  Installed skill: $skill_name"
done

# Copy shared references
mkdir -p "$SKILLS_DIR/shared-references"
for ref_file in "$SCRIPT_DIR"/shared-references/*; do
    filename=$(basename "$ref_file")
    # Don't overwrite existing config if user already has one
    if [ "$filename" = "config.md" ] && [ -f "$SKILLS_DIR/shared-references/config.md" ]; then
        echo "  Skipped shared-references/config.md (already exists — won't overwrite your config)"
    else
        cp "$ref_file" "$SKILLS_DIR/shared-references/$filename"
        echo "  Installed shared-references/$filename"
    fi
done

echo ""
echo "Done! Next steps:"
echo "  1. Edit $SKILLS_DIR/shared-references/config.md with your Mixpanel/Notion/Slack IDs"
echo "  2. Edit $SKILLS_DIR/shared-references/events.md with your Mixpanel event names"
echo "  3. Make sure your MCP servers (Mixpanel, Notion, Slack) are configured in Claude Code"
echo ""
echo "Try it out: open Claude Code and type /business-pulse"
