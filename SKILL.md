---
name: meeting-prep
description: Research today's external meetings and DM a Slack digest with deeply contextual prep questions for each one. Pulls Google Calendar, filters out internal-only meetings, researches each external company and attendee via web search (plus Affinity CRM notes if available), and generates 3-5 synthesis questions per meeting that reference specific facts — not surface-level diligence. Use this skill whenever the user asks for "today's meetings", "morning prep", "meeting briefing", "prep questions", "what should I ask in my calls today", or wants research done on upcoming calls, founder pitches, or LP meetings — even if they don't name the tool. Also triggers the scheduled morning briefing.
---

# Meeting Prep

Turns the morning "what's on my calendar today and what should I actually ask" into a researched, contextual briefing delivered as a Slack DM. Designed for VC partners, principals, and associates who take 3–8 external meetings a day and want to walk in with questions that show they did the work.

## When to use

Trigger this skill when the user asks any of:

- "What are my meetings today?" / "Run my morning prep"
- "Prep me for today's calls" / "Give me questions for today"
- "What should I ask in my meeting with <company>?"
- "Research my calendar" / "Research today's founders"
- Scheduled morning briefing (auto-triggered ~8am)

If the user has named a *specific* meeting and wants deep prep on just that one, still use this skill — just scope the research to that single meeting.

Do **not** use this skill when the user is asking to *schedule* a meeting — that's `scheduling-bot`.

## Required tools

This skill depends on MCP connectors the user has configured. Match on tool purpose, not the hash prefix — the prefix varies per install.

- Google Calendar MCP exposing `*__list_events`, `*__list_calendars`, `*__get_event`
- Slack MCP exposing `*__slack_send_message`, `*__slack_search_users`, `*__slack_read_user_profile`
- `WebSearch` and `WebFetch` (built-in)
- Optional: `AFFINITY_API_KEY` in environment — enables CRM cross-reference

If Google Calendar or Slack MCPs aren't connected, stop and show the user the recovery block in `Preflight`. Affinity is optional; if it's missing, note that in the digest and continue.

## Preflight — run this BEFORE anything else, every single invocation

Four checks, in order. The first that fails: stop, show the user the recovery block for that check, do not continue. A clean preflight pass takes <5 seconds. Don't skip "because we ran it recently" — tokens expire, MCPs disconnect, channels get renamed.

### Check 1 — Google Calendar MCP is connected

Look at this session's available tools for names matching `*__list_events` and `*__list_calendars`. If absent:

> The Google Calendar MCP isn't connected in this session. Recovery:
> 1. In Claude Code, run `/mcp` to see configured connectors.
> 2. If no Google Calendar connector is listed, add one (any Google Calendar MCP that exposes `list_events` works).
> 3. Grant calendar read permission on first use.
> 4. Ask me to run the skill again.

### Check 2 — Slack MCP is connected

Look for tools matching `*__slack_send_message` and `*__slack_read_user_profile`. If absent:

> The Slack MCP connector isn't available. Recovery:
> 1. In Claude Code, run `/mcp` and confirm a Slack connector is listed.
> 2. If not, add one (any Slack MCP that exposes send_message + read_user_profile works).
> 3. Ask me to run the skill again.

### Check 3 — DM target is resolvable

The digest gets DM'd to the user themselves. Resolve their Slack identity via `slack_read_user_profile` (no args — returns the authenticated user's own profile). Cache the returned `user_id` for this run. If the call fails, show:

> I can't resolve your Slack identity. The Slack MCP may be connected but not authenticated as a user. Reconnect via `/mcp` and retry.

The DM target is the user's own `user_id` — `slack_send_message` treats a user ID as a DM channel.

### Check 4 — Internal email domain is known

The skill filters out meetings where *every* attendee shares the user's domain. Determine the user's domain from their email (e.g., `hendrick@palmdrive.vc` → `palmdrive.vc`). Palm Drive's domain is `palmdrive.vc`. If the user's email is configured in context (e.g., `hendrick@palmdrive.vc`), use that. Otherwise ask once, then save as `MEETING_PREP_INTERNAL_DOMAIN` so you don't ask again.

Teams can override via env var if they want multiple internal domains: `MEETING_PREP_INTERNAL_DOMAIN=palmdrive.vc,palmdrive.com`.

## Workflow

Run the steps in order. When invoked on a schedule (no live user), make best-effort judgments at ambiguous points and flag uncertainty in the digest rather than stopping.

### 1. Pull today's events

Use `list_events` on the user's primary calendar for today in their local timezone (start-of-day → end-of-day). Capture for each event:

- `id`, `summary` (title), `start`, `end`, `description`
- `attendees[]` with email + response status
- `location` (for dial-in info) and `conferenceData` if present
- Any URLs or docs linked in the description

### 2. Filter to external meetings

Skip an event if **all** attendees' emails end in the user's internal domain(s). Also skip:

- Events marked "out of office", "focus time", "lunch", "block", "OOO", "hold" (case-insensitive match on title)
- All-day events (likely travel/OOO markers, not meetings)
- Events the user declined (`responseStatus: declined` for the user themselves)
- Events with zero attendees (personal reminders)

External meetings = at least one attendee whose email does *not* match the internal domain. Keep the full list; you'll research each.

If zero external meetings remain, send a short Slack DM: *"No external meetings today. ☕"* (or similar — no emoji if user prefers). Done.

### 3. For each external meeting, extract the research targets

For each surviving meeting, build a research target:

- **Company**: infer from the dominant non-internal email domain (e.g., `jane@acme.com` → `acme.com` → Acme). If the title contains a company name ("Intro to Acme", "Palm Drive <> Acme"), prefer that. When ambiguous, use both in search.
- **Primary attendee**: the external person. If multiple, prioritize the one with the highest seniority signal in their email local-part ("ceo@", "founder@") or whose name appears in the meeting title.
- **Meeting type signal**: from title + description — pitch, follow-up, LP update, co-investor sync, existing-portfolio check-in, intro. This shapes which questions matter.
- **Linked context**: any decks, data rooms, memos linked in the description — note the URLs.

### 4. Research the company and attendee

This is the part that makes or breaks the output. Do not skimp here. Target 5–8 minutes of research per meeting.

For each meeting, run searches in this order, stopping when you have enough material for synthesis:

1. **Company product and positioning** — search: `"<Company>" product` OR `"<Company>" pricing` OR their website. Visit their homepage and (if exists) their /about, /pricing, /customers pages via `WebFetch`. Capture: what they sell, ICP, pricing if public, named customers.

2. **Recent news (last 6 months)** — search: `"<Company>" 2025 OR 2026 funding OR launch OR hire`. Capture: latest round (size, lead, valuation if public), notable hires, product launches, pivots, strategic announcements.

3. **Founder / attendee background** — search: `"<Full Name>" "<Company>" LinkedIn` and `"<Full Name>" background`. Capture: prior companies, notable roles, any writing/podcasts/talks, specific things they've built or shipped.

4. **Competitive / market context** — search: `"<Company>" vs` or `"<Market category> 2026 funding`. Capture: named competitors, recent competitor moves, category dynamics.

5. **Affinity cross-reference (if enabled)** — if `AFFINITY_API_KEY` is set, call:
   ```bash
   curl -s "https://api.affinity.co/organizations?term=<urlencoded-company>" \
     -H "Authorization: Bearer $AFFINITY_API_KEY"
   ```
   If a match exists, pull the entity's notes via `GET /notes?organization_id=<id>`. Surface: most recent note date, author, one-line summary. This is often the *single highest-value* input — prior internal conversations contain things no amount of web searching will find.

Record every fact as `(source_url, one-line summary)` so the digest can cite. Never fabricate. If you can't find something, the honest answer is "couldn't find recent funding info" — that's better than guessing.

### 5. Generate 3–5 contextual questions per meeting

This is the whole point of the skill. Read `references/question_patterns.md` before drafting if this is the first meeting of the run — it has the formula, the anti-patterns, and worked examples.

The short version: a good question cites **at least two specific facts from your research** and asks the founder/attendee to reason about a **tension, tradeoff, or strategic choice** that emerges from those facts. It should be impossible to answer with a rehearsed pitch line.

Bad (generic diligence — do not produce these):
- "What's your go-to-market strategy?"
- "How do you think about competition?"
- "What's your moat?"
- "Walk me through the team."

Good (synthesis — produce these):
- "Your Series A coverage in TechCrunch led with enterprise logos, but your pricing page suggests a strong self-serve motion starting at $49/mo. How are you resourcing those two motions today, and which do you expect to drive the next $5M of ARR?"
- "You hired <Name> from <PriorCo> last quarter — they built the <specific system> there. How has that shaped how you're thinking about <architecture/market choice that's visible from the outside>?"
- "<Competitor> just announced <specific move from your research>. Given your distribution through <channel from their site>, how do you think about the risk of category definition being captured by a better-funded player — and does it change what you do in the next two quarters?"

Each question must pass this check before you include it: *"If the founder has a polished pitch deck, can they answer this in a canned way?"* If yes, rewrite or drop it.

Generate 3–5 questions per meeting. Rank them by depth — the most synthesis-heavy goes first. It's OK to include one simpler "texture" question at the end (e.g., "What's a recent customer conversation that surprised you?") — but not more than one, and never as the lead.

### 6. Compose the Slack DM digest (split + threaded)

Send the digest as **one parent message + one threaded reply per external meeting**. A single long message reliably trips Slack's block-length validator (observed empirically — the `invalid_blocks` error surfaces somewhere between 3000–4000 chars when the message also contains many links and formatting). Splitting also makes each meeting skimmable on mobile.

Use the markdown flavor the connected Slack MCP expects. For the Salesforce-built Slack MCP, that's **standard markdown**: `**bold**`, `_italic_`, `` `code` ``, `- bullets`. For legacy Slack `mrkdwn` connectors, use `*bold*` / `_italic_` instead. If you're unsure, standard markdown is the safer default — mrkdwn will treat `**` as literal asterisks (readable, just less pretty) rather than erroring.

**Never use triple-hyphen `---` separators.** Slack renders them as horizontal-rule blocks that sometimes fail validation when combined with long content. Use blank lines or bold headers instead.

**Parent message** — short, high-signal, read at a glance. Template:

```
**Meeting prep — <Day, Month DD>**

<N> external meetings + <M> info-only (no attendees on invite).

<optional warnings — back-to-back slots, double-booked slots, OOO conflicts>

Sending meeting-by-meeting in thread.
```

**Threaded replies** — one per external meeting, in chronological order. Aim for <2500 chars each. Template:

```
**<HH:MM tz> — <Company> (<meeting type>)**

_<Primary attendee>, <their role>_

<2–3 sentence context synthesizing the most important facts, plus any interesting tension you noticed — this is where you set up the questions. If Affinity matched, prefix with "📇 Prior note (<date>, <author>): <one-line>." Flag as cold if >90 days old.>

1. <question 1 — the most synthesis-heavy>
2. <question 2>
3. <question 3>
4. <question 4, if warranted>

Sources: [<label>](<url>) · [<label>](<url>) · [<label>](<url>)
```

**Info-only entries** (meetings with no attendees — "Coffee", "meet X"): bundle these into a single short threaded reply rather than one reply each. Note the time and any location, and flag if they overlap. No research, no questions.

Timezone: the user's local (calendar metadata `timeZone` field). Order: chronological.

### 7. Send the digest

1. Call `slack_send_message` with `channel=<user_id>` (resolved in preflight) and the parent message. Capture the returned `message_ts` from the response.
2. For each external meeting, call `slack_send_message` with `channel=<user_id>`, `thread_ts=<parent_message_ts>`, and the meeting's reply body.
3. Send info-only bundle (if any) as one more threaded reply.
4. On success, post a short confirmation in the current conversation (not Slack): *"Sent today's prep to your Slack DM — N external meetings covered, threaded under one summary."*

**If any send fails** (most commonly `invalid_blocks`):

- Shorten the offending message: drop the Sources line, tighten the Context to 1 sentence, remove any remaining special characters.
- Retry once. If still failing, show the user that specific meeting's content inline in the conversation and continue with the remaining replies.
- Never silently drop a meeting — the whole point is to deliver the prep.

## Question-writing philosophy

The whole skill rises or falls on the question quality. If questions default to generic, the skill is worse than useless — it trains the user to think they're prepared when they aren't.

Four rules, always:

1. **Two facts, one tension.** Every question cites ≥2 specific facts from research and points at a tension between them (or between a fact and a market dynamic). Facts = things with names, numbers, dates, or direct quotes. "They sell software" is not a fact. "They charge $49/mo per seat starting at 5 seats per their pricing page" is a fact.

2. **Can't be answered by the pitch deck.** If a pitch deck's first 5 slides answer the question, it's not a good question. Probe where the pitch stops.

3. **Force the founder to reason, not recite.** A good question creates 10–30 seconds of visible thinking. If the answer is a one-liner, you asked the wrong thing.

4. **Stay on offense, not attack.** These are conversations, not cross-examinations. Curious-but-specific beats adversarial. The question "How are you resourcing both motions?" is better than "Isn't your go-to-market contradictory?"

When research is thin (new company, no press, no prior notes), say so in the digest and drop to 2 questions instead of 3–5. Do not pad with generics to hit a number.

See `references/question_patterns.md` for extended examples.

## Running on a schedule

The user wants this each morning. Two supported modes:

### Mode A — Claude Code scheduled-tasks MCP (recommended for solo users)

Use the `mcp__scheduled-tasks__create_scheduled_task` tool (if available) to register:

- **Schedule**: `0 8 * * 1-5` (8am on weekdays, user's local tz)
- **Prompt**: `Run the meeting-prep skill for today.`
- **Name**: `morning-meeting-prep`

### Mode B — Companion schedule repo (recommended for teams)

For shareable, cron-driven scheduling, mirror the `lp-crm-sync-schedule` pattern: a tiny repo with an install script that writes a launchd plist (macOS) or systemd timer (Linux) invoking `claude -p "run the meeting-prep skill"` at 8am weekdays. Each teammate clones and runs the installer once.

See `README.md` for the team install walkthrough.

## Failure modes and recovery

- **Calendar has 20+ meetings today** — still do all of them, but research depth drops. Cap at 4–5 searches per meeting instead of 5–8. Note in the digest: *"Heavy day — research is lighter than usual."*
- **Company domain doesn't resolve to a website** — common for stealth-mode startups. Use the primary attendee's LinkedIn and any email signature/footer visible in the invite description as your starting point. Flag in the digest: *"Stealth — research limited to founder background."*
- **Web search returns nothing relevant** — don't give up and write generics. Widen the query (drop company name, search by founder name). If still nothing, drop to 2 questions and say so.
- **Meeting title is cryptic** ("sync", "catchup", "call") — infer type from attendee emails and Affinity notes. If still unclear, include a first-line "meeting goal check-in" question: *"Quick check — what outcome would make this call a win for you?"* (this is the one time a generic-sounding question is OK, because unclear context is a real state.)
- **User has back-to-back meetings with no gaps** — include a 1-line note at the top of the digest: *"⚠️ No buffer between meetings 2–5. Consider a 5-min break."*
- **Slack send fails** — show the digest inline, explain the error. Do not retry silently.
- **Affinity returns 401** — API key expired. Note "Affinity lookup skipped (auth)" in the digest and continue with web-only research.

## What this skill explicitly does NOT do

- **Does not send any messages on the user's behalf except the self-DM digest.** No emails, no founder outreach, no calendar edits.
- **Does not modify calendar events or Affinity data** — read-only across the board.
- **Does not fabricate research.** If a fact isn't sourced, it doesn't go in the digest.

## Reference files

- `references/question_patterns.md` — extended good/bad question examples, by meeting type (founder pitch, LP check-in, co-investor sync, existing portfolio)
