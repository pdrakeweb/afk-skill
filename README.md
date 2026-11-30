# afk-skill

A Cowork / Claude Code skill that governs autonomous work **while you are away
from keyboard**.

It is not a productivity maximizer. Its purpose is narrower and more useful:
make sure every decision taken in your absence is one you'd have agreed with —
and that every decision that isn't is still waiting for you, undamaged, when
you get back.

Two failure modes matter equally, and most of the skill is about the second:

1. **Doing something unwanted** — guarded by the stakes tiers.
2. **Getting stuck and doing nothing** — guarded by the departure sequence, the
   human-approval guard, the delegation supervisor, and routing questions to the
   council instead of to you.

> The default when uncertain is **stop and log**, not proceed. Unfinished work
> is cheap. An unwanted irreversible action is not. But an agent frozen for six
> hours on a permission prompt is a *wasted* absence, and that is preventable.

## Triggering

Say any of:

```
I'm going AFK for 3 hours
AFK mode
heading out, back around 5
I'll be offline until tomorrow morning
going dark until Monday — no comms
```

The skill extracts the duration if you give one and asks once if you don't.
On return, `"I'm back"` / `"what did I miss"` runs the return briefing.

## What it does

**1 — Departure sequence.** Everything here can *only* be done while you're
present, so it runs first and fast:

- **Remote Control preflight.** Checks whether notifications can reach your
  phone. It **cannot enable Remote Control** — `/remote-control` is a UI
  command no agent can invoke — so it tells you to run it before you go. The
  answer changes behaviour: with no channel, the skill runs in **conservative
  mode**, where medium decisions that aren't trivially reversible get blocked,
  because an error would compound unwatched for the whole window.
- **Expertise questions, asked immediately.** Everything needing *your specific
  knowledge* — business context, intent behind existing code, whether a
  constraint is real — batched into one list with defaults. Not things it could
  research or council; things only you know.
- **Permission pre-authorization sweep.** A permission prompt while you're away
  is a stalled session. It enumerates the specific commands, network access, and
  MCP servers the queued work will hit and gets them approved in one batch.
  Grants are recorded **verbatim with their scope** — a grant of "`alembic
  upgrade` on dev" is not a grant on staging. An unanswered request is a denial.
- **Outward actions, asked once.** Which pushes, PRs, merges, and sends you
  allow — and any allowances already written in the repo's own instructions.
  Each is recorded in `.afk/grants` with its source.
- Then the ordinary pending decisions, the work queue (the scope boundary for
  the whole absence) with caps, and arming: the `.afk/` state directory, the
  gate hook with a self-test, and the supervisor clock.

**2 — Stakes tiers.** Every decision is classified before it is acted on. On a
boundary, it goes to the **higher** tier.

| Tier | Examples | Behaviour |
|---|---|---|
| **Low** | editing code, tests, refactors, research, local commits, a non-force push to a feature branch, a draft PR | Decide, act, log with rationale + reversal steps |
| **Medium** | architecture, new files/repos, new dependency, a substantive reply you allowed | Convene the [council skill](https://github.com/pdrakeweb/council-skill); act on the verdict; log the debate |
| **High** | force-push, push/merge to `main`, publish/deploy, money, contacting a new party, deleting data — unless you explicitly allowed it; credentials and consent always | **STOP.** Write `.afk/blocked/BLOCKED_<timestamp>.md` and move on |

It **may** push, merge, send and the like when you explicitly allowed it (at
departure, in the repo's `CLAUDE.md`, or in the task itself — recorded with its
source), when it is the inherent side effect of a tool you asked it to use, or
when it is easily reversible. The full policy is
[`afk/references/tiers.md`](afk/references/tiers.md).

A **gate hook** backs this up: at departure the skill installs a PreToolUse hook
that refuses force-pushes, pushes to protected branches, publishes and the like
unless `.afk/grants` allows them — for sub-agents as well as the supervisor —
self-tests it, and removes it on return. It is a backstop for mis-tiered work,
not the policy ([`gate.md`](afk/references/gate.md) lists its limits).

There is **no confidence level that unlocks the high tier** — not even a
high-confidence council verdict. The council rules on what is *wise*, not on
what you have *authorized*. The verdict goes *inside* the `BLOCKED_` file as a
recommendation, so you can act on it in one keystroke when you're back.

**3 — Questions go to the council, not to you.** Any question that would
normally have produced a "which would you prefer?" turn — from the supervisor or
any sub-agent — is packaged as a council brief and run instead. That's the rule
that keeps the session moving. Three exceptions: high-tier things (blocked),
things only you know (blocked, and they should have been caught at departure),
and things answerable by just looking (go look).

**4 — Human-approval guard.** Most AFK failures aren't bad decisions; they're an
agent 80% through an approach that turns out to need a human. So before starting
anything: *does this approach require a human at any point?* If yes, pick a
different approach now or block it now. Ships with a table of the usual
offenders — `git rebase -i`, `npm login`, OAuth, `sudo`, CAPTCHAs, bare `npm
install` — and their non-interactive alternatives. Never disables a safety check
to dodge a prompt.

**5 — Delegated execution.** The main agent **doesn't do the work**. It spawns a
background sub-agent per queue item and supervises: watching for stalls,
`TaskStop`-ing stuck workers, and respawning with an explicit failure brief
("previous attempt died at `npm install` waiting on a peer-dep prompt — use
`npm ci`; if the lockfile is stale that's a BLOCK, not a thing to resolve").

An agent stuck on a permission prompt *cannot report that it's stuck* — that's
what being stuck means — so something outside it has to notice. An agent busy
doing the work has no attention left to notice, and its context fills. Two
retries maximum, each with new information; never the same brief twice. Three
failures is a signal about the approach, not the agent.

Sub-agents are briefed to **return, not ask**: "returning with a question is a
successful outcome and costs the session nothing; stalling costs it hours."

**6 — Decision log.** Every decision (not every action) goes to
`.afk/log_YYYY-MM-DD.md` with rationale, alternatives considered, and how to
reverse it. Intent is logged *before* acting, so a crash mid-action leaves a
recoverable record.

**7 — Comms.** Acknowledge-only by default: *"The user is AFK until ~17:00. I've
flagged this for them."* Never agrees to a deadline, scope, price, or meeting;
never speaks to your availability or opinions; never contacts someone new
unless you allowed it. Anything beyond an acknowledgement needs your allowance
for that kind of reply, and then goes through the council.

**8 — Return briefing.** Ordered so anything needing action sits above anything
that's merely news: do-this-first → blocked → questions the council couldn't
answer → needs review → allowances recorded → completed → decisions →
**stalls, retries, caps** → messages → in flight. Then it stops and waits: you being back is not an
approval.

The stalls section is where the *next* absence gets better — a stall on a
missing permission is a permission to pre-authorize next time, and it says so
explicitly rather than leaving you to infer it from a symptom.

## The clock, and what it honestly can't do

The supervisor wakes every ~5 minutes on a re-armed timer, whether or not
anything happened — stalled workers send no notification, so nothing else
would wake it. Each tick checks for a takeover, writes a **heartbeat** to
`.afk/progress.md`, checks for stalled workers and the absence caps, and
re-arms. The heartbeat is written by the supervisor itself, so it is proof the
supervisor is alive, not just that a shell loop is.

**It cannot fix Remote Control.** `/remote-control` is a UI command; no agent
can invoke it. Remote Control is checked when a push is actually needed; two
consecutive failures count as a loss. Then it logs the loss, switches to
conservative mode, tries one push anyway, **goes dark**, and puts *"re-run
`/remote-control`"* at the top of your return briefing with the window during
which nothing could reach you.

## Going dark, and taking over

A session that loses Remote Control isn't broken — it's **unobservable**. Two
things you can do:

- **Follow along:** `tail -f .afk/progress.md` (or open it). One line per state
  change, plus the heartbeat — so "no entries" is never ambiguous between
  *nothing is happening* and *the session is dead*.
- **Take over:** start a new Claude Code session in the same directory with
  Remote Control working and say **"take over the AFK session"**.

The two sessions share a filesystem and nothing else, so every signal is a file
under `.afk/handoff/gen-N/`. The new session wins a `mkdir` lock and writes a
request; the old one **quiesces before describing** (stops sub-agents,
WIP-commits), writes a knowledge dump and a sentinel last, and stops; the new
one verifies the dump against git (**believe git**), writes an ack, and resumes
under the same grants, verbatim. Owner ids and generation numbers make sure a
stale file or a late-waking old session can never act. The dump's most valuable
section is **"tried and failed, and why"**.

Warm or cold is decided on the heartbeat: under 12 minutes, alive — request the
dump, never seize; over 25 minutes, cold takeover, a labelled reconstruction
from artifacts. Full protocol: [`handoff.md`](afk/references/handoff.md).

## Council integration, and the fallback

Medium-stakes decisions **and every question that arises** go to the
[`council`](https://github.com/pdrakeweb/council-skill) skill with numbered
options — a lite council for trivially reversible choices, a full one
otherwise. AFK reads the machine-readable trailer (v1) and:

- **high / medium** confidence → proceed with the chosen option (medium first
  checks anything it can verify locally)
- **low**, no verdict, or an unreadable trailer → **do not proceed.** Block and
  defer. A council that did not decide fails closed.

Every missing fact the council names is carried into your return briefing as
"questions the council couldn't answer". Contract:
[`council-contract.md`](afk/references/council-contract.md).

**If the council skill is not installed**, medium-stakes decisions fall back to
best-effort: reason through the case in writing, act only at the
easily-reversible end of medium, and log the entry flagged `⚠ UNVERIFIED`. Every
unverified decision gets its own heading in the return briefing.

## Files it writes

All under `.afk/` in the working directory, which departure adds to
`.git/info/exclude` so nothing is ever committed by accident:

| File | Purpose |
|---|---|
| `.afk/session.md` | Owner, generation, status token, times, runtime, Remote Control, mode, gate, caps, work queue, **grants and denials verbatim with scope**, expertise answers, pre-authorizations |
| `.afk/grants` | Explicit allowances, one regex per line, each with its source |
| `.afk/progress.md` | Append-only follow-along log with the heartbeat |
| `.afk/log_YYYY-MM-DD.md` | Decisions (tier, rationale, alternatives, reversal), stalls, retries, caps, infrastructure events, messages |
| `.afk/blocked/BLOCKED_<ts>.md` | One per blocked decision: what's needed, the council's recommendation, exact current state |
| `.afk/handoff/gen-N/` | Only during a takeover: locks, request, dump, sentinel, ack |
| `.afk/gate/`, `.afk/afk_gate.sh` | The gate hook and its install record |

`.afk/session.md` staying `ACTIVE` is what lets a fresh session resume under AFK
rules rather than assuming you're back because something got typed — you may
just be checking in from a phone.

## Build and deploy

```powershell
.\build.ps1              # → afk.skill
.\build.ps1 -Zip         # → afk.skill + afk.zip
.\deploy.ps1             # INSTALL into Claude Desktop on this machine
.\publish.ps1            # build, then copy to <Dropbox>\Skills
.\deploy.ps1  -DryRun    # either script; show what would happen, write nothing
.\publish.ps1 -DryRun
```

| Script | Target | Use when |
|---|---|---|
| `deploy.ps1` | Claude Desktop's local skills-plugin dir on **this machine** | You want to *use* the skill here |
| `publish.ps1` | `<Dropbox>\Skills` | You want the package on your other machines, or to upload it |

```bash
./build.sh               # same, on macOS / Linux / Git Bash
./build.sh --zip
```

`build.sh` and `build.ps1` produce **byte-identical archive contents**, so it
doesn't matter which one runs. Both validate before packaging and refuse to
build on a folder/frontmatter name mismatch, an illegal name, an empty or
>1024-char description, or the two version stamps disagreeing.

Both scripts build first, so a failed validation aborts them and a package that
doesn't validate never reaches Claude Desktop or the shared folder.

`deploy.ps1` is the **skeleton's** installer, adopted here: it auto-detects the
nested `skills-plugin\<guid>\<guid>\skills\` layout, mirrors with robocopy
`/MIR` **excluding `data\`** so runtime state survives a redeploy, keeps 5
backups, and registers the skill in `manifest.json` — Claude Desktop only loads
skills listed there, so a bare file copy is invisible. **Restart Claude Desktop
afterward.**

`publish.ps1` resolves Dropbox from `%LOCALAPPDATA%\Dropbox\info.json` and keeps
the last 5 packages in `Skills\.backups\`, since Dropbox syncs deletions too.
Override with `-Destination`.

For web and mobile, upload `afk.skill` via **Settings → Capabilities → Skills**
— that creates an account-synced copy which then takes precedence over local
files everywhere, including desktop. Install
[`council-skill`](https://github.com/pdrakeweb/council-skill) alongside it for
the medium-stakes path.

## Relationship to the skeleton

Built from scratch rather than from
[claude-skill-skeleton](https://github.com/pdrakeweb/claude-skill-skeleton) —
this is a pure-Markdown skill with no API, no cache, and no Python CLI, so the
skeleton's SQLite machinery has nothing to do. It keeps the skeleton
conventions that apply: two matching semver stamps validated at build time
(`SKILL.md` frontmatter + `afk/VERSION`), build-time name/description
validation, bump-on-every-commit, `git tag vX.Y.Z`. See [CLAUDE.md](CLAUDE.md).

## Prior art

Surveyed before writing. The existing "AFK" skills solve a **different**
problem — remote-controlling a session from your phone — and none of them
implement stakes tiers, a blocked-decision protocol, or a return briefing:

- [wickdninja/afk](https://github.com/wickdninja/afk) — drive sessions from
  Slack/iMessage. Complementary, not overlapping: pair it with this skill if
  you want a comms channel while away.
- [gmotyl/afk-claude-telegram-bridge-skill](https://github.com/gmotyl/afk-claude-telegram-bridge-skill) — same category, via Telegram.
- [allanninal/claude-code-skills](https://github.com/allanninal/claude-code-skills) `autonomous-skill` — multi-session task decomposition; no AFK semantics or decision governance.

## License

MIT — see [LICENSE](LICENSE).
