# meeting-prep

A Claude Code skill that researches your external meetings for the day and DMs you a Slack digest with deeply contextual questions to ask — not surface-level diligence.

Designed for VC partners, principals, and associates who take 3–8 external meetings a day.

## What it does

Every morning (or on demand):

1. Pulls today's events from your Google Calendar
2. Filters out internal meetings (where everyone shares your company's email domain)
3. For each external meeting, researches the company and attendees — product, recent news, funding, founder background
4. Cross-references Affinity CRM for any prior notes (if you have Affinity set up)
5. Generates 3–5 synthesis questions per meeting that reference specific facts
6. DMs you the digest as a single Slack message, ordered by meeting time

## Install (per teammate, one time)

### 1. Clone this repo

```bash
git clone <repo-url> ~/pd-meeting-prep-skill
```

### 2. Symlink into Claude Code skills

```bash
mkdir -p ~/.claude/skills
ln -s ~/pd-meeting-prep-skill ~/.claude/skills/meeting-prep
```

### 3. Connect the required MCP connectors

In Claude Code, run `/mcp` and make sure these are connected:

- A **Google Calendar** MCP (any flavor that exposes `list_events` / `list_calendars`)
- A **Slack** MCP (any flavor that exposes `send_message` / `read_user_profile`)

If they aren't connected, add them via `/mcp`. First-run permissions will be requested automatically.

### 4. (Optional) Set up Affinity cross-reference

If your team uses Affinity CRM, you can cross-reference prior notes. The installer creates `~/.meeting-prep.env` (outside the skill directory, so re-packaging can never leak your key):

```bash
# Open the env file and paste your key after AFFINITY_API_KEY=
$EDITOR ~/.meeting-prep.env
```

The installer also adds this line to your `~/.zshrc` so the key loads into every shell (required for scheduled/headless runs):

```bash
[ -f ~/.meeting-prep.env ] && set -a && source ~/.meeting-prep.env && set +a
```

Generate an Affinity API key at: https://palmdrive.affinity.co/settings/manage-apps (Settings → API → Generate API key).

If you skip this step, the skill still works — it just won't surface your prior Affinity notes in the digest.

### 5. Run it once manually

In Claude Code, say:

> Run the meeting-prep skill for today.

You should see a Slack DM from yourself within about a minute per external meeting.

### 6. Schedule the morning run

Pick one of the two options below.

#### Option A — Claude Code scheduled-tasks MCP (simplest)

In Claude Code, say:

> Use the scheduled-tasks MCP to schedule the meeting-prep skill at 8am every weekday.

This registers a cron-style schedule that Claude Code will run automatically.

#### Option B — System cron via launchd (macOS) or systemd (Linux)

For a more robust, OS-level schedule that runs even if Claude Code isn't open:

See the companion repo [`meeting-prep-schedule`](https://github.com/hendrickPD/meeting-prep-schedule) (same pattern as `lp-crm-sync-schedule`).

It installs a launchd plist that wakes Claude Code at 8am weekdays and runs `claude -p "run the meeting-prep skill for today"`.

## How it produces better questions than you'd get cold

The skill's output is only as good as the research that feeds it, and the research is only useful if the questions *synthesize* across facts rather than recite them. The skill is explicitly trained (via `references/question_patterns.md`) to:

- Cite at least two specific facts in every question
- Point at a tension or tradeoff that emerges from those facts
- Refuse to produce generic diligence questions ("what's your moat")
- Drop to fewer questions when research is thin, rather than pad with generics

See `references/question_patterns.md` for worked examples by meeting type.

## Customizing for your team

The defaults assume Palm Drive's setup:

- Internal email domain: `palmdrive.vc`
- DM target: the authenticated user themselves

To change the internal domain, set:

```bash
echo "MEETING_PREP_INTERNAL_DOMAIN=yourfirm.com" >> ~/.meeting-prep.env
```

Multiple domains: comma-separate (`palmdrive.vc,palmdrive.com`).

## Troubleshooting

- **"Google Calendar MCP isn't connected"** — run `/mcp` in Claude Code and add one.
- **"Can't resolve your Slack identity"** — the Slack MCP is connected but not authenticated as a user. Reconnect via `/mcp`.
- **Digest is generic / low-quality** — usually a sign that web search returned thin results. Check `references/question_patterns.md` to see what the skill is aiming for, and consider whether Affinity cross-reference would help (Step 4 above).
- **Affinity 401** — API key expired. Generate a new one at https://palmdrive.affinity.co/settings/manage-apps and update `~/.meeting-prep.env`.

## What this skill does NOT do

- Does not send any messages on your behalf beyond the self-DM digest
- Does not modify calendar events or Affinity data (read-only across the board)
- Does not fabricate research — if a fact isn't sourced, it doesn't appear in the digest

## License

Internal Palm Drive tooling. If you're sharing with non-Palm-Drive teams, strip the Affinity `palmdrive.affinity.co` URL references and swap for their own subdomain.
