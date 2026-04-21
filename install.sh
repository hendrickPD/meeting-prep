#!/usr/bin/env bash
# meeting-prep installer
# Symlinks this repo into ~/.claude/skills and scaffolds .env OUTSIDE the repo
# (so re-packaging the skill can never leak secrets).
set -euo pipefail

REPO_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
SKILLS_DIR="$HOME/.claude/skills"
LINK_PATH="$SKILLS_DIR/meeting-prep"
ENV_PATH="$HOME/.meeting-prep.env"

echo "Installing meeting-prep skill from $REPO_DIR"

mkdir -p "$SKILLS_DIR"

if [ -L "$LINK_PATH" ]; then
  echo "Symlink already exists at $LINK_PATH — leaving in place."
elif [ -e "$LINK_PATH" ]; then
  echo "ERROR: $LINK_PATH exists and is not a symlink. Remove or rename it and re-run." >&2
  exit 1
else
  ln -s "$REPO_DIR" "$LINK_PATH"
  echo "Symlinked $LINK_PATH -> $REPO_DIR"
fi

if [ ! -f "$ENV_PATH" ]; then
  cp "$REPO_DIR/.env.example" "$ENV_PATH"
  chmod 600 "$ENV_PATH"
  echo "Created $ENV_PATH (chmod 600). Edit to add AFFINITY_API_KEY if you use Affinity."
else
  echo "$ENV_PATH already exists — leaving in place."
fi

SHELL_RC="$HOME/.zshrc"
SOURCE_LINE='[ -f ~/.meeting-prep.env ] && set -a && source ~/.meeting-prep.env && set +a'

if [ -f "$SHELL_RC" ] && ! grep -qF "$SOURCE_LINE" "$SHELL_RC"; then
  echo "" >> "$SHELL_RC"
  echo "# meeting-prep skill env" >> "$SHELL_RC"
  echo "$SOURCE_LINE" >> "$SHELL_RC"
  echo "Added env loader to $SHELL_RC. Run 'source $SHELL_RC' to pick it up."
fi

cat <<'EOF'

Next steps:

  1. In Claude Code, run /mcp and confirm Google Calendar + Slack MCPs are connected.
  2. (Optional) Add AFFINITY_API_KEY to ~/.meeting-prep.env for CRM cross-reference.
  3. source ~/.zshrc   # load env into current shell
  4. Test: in Claude Code, say "Run the meeting-prep skill for today."
  5. Schedule: say "Schedule the meeting-prep skill at 8am every weekday."

Done.
EOF
