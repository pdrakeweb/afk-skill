# Templates

Copy these verbatim. A consistent shape is what makes the record skimmable after
a seven-hour absence, greppable afterwards, and parseable by a takeover session.

**This file owns every template, including the return briefing.**

Conventions for every file under `.afk/`:

- **Timestamps are ISO-8601 UTC** (`2026-07-26T09:12:00Z`). Filenames use the
  same with `-` for `:` (`2026-07-26T09-12-00Z`). Render local times only in
  what the user reads (the briefing, the "Go" line), and label them.
- **Headers are `Key: value` lines** — one per line, no bold, no bullets — so a
  takeover session can read them with `sed -n 's/^Key:[[:space:]]*//p'`.
- Everything lives under `.afk/`, which departure adds to `.git/info/exclude`.

| File | Written | Purpose |
|---|---|---|
| `.afk/session.md` | departure; updated on mode, gate, cap, and takeover changes; closed at return | Session state and the takeover token |
| `.afk/grants` | departure, and whenever an allowance is recorded | Explicit allowances, one regex per line, with source |
| `.afk/progress.md` | from departure, append-only | Follow-along log and heartbeat |
| `.afk/log_<YYYY-MM-DD>.md` | append-only | Decisions, stalls, blocks, messages |
| `.afk/blocked/BLOCKED_<ts>.md` | per block | One blocked decision each |
| `.afk/resume/<job>.md` | per long job | Checkpoint (`execution-patterns.md`) |
| `.afk/handoff/gen-N/` | during a takeover | Request, dump, sentinel, ack (`handoff.md`) |
| `.afk/gate/`, `.afk/gate.conf`, `.afk/afk_gate.sh` | departure | The gate (`gate.md`) |

---

## `.afk/session.md`

```markdown
# AFK session
Owner: afk-20260726T091200Z-4f2a
Gen: 1
Status: ACTIVE
Departed: 2026-07-26T09:12:00Z
Expected-back: 2026-07-26T17:00:00Z
Runtime: claude-code-cli
Remote-Control: connected
Mode: normal
Gate: active (selftest 2026-07-26T09:15:10Z, supervisor + sub-agent)
Council: installed (trailer v1)
Comms: acknowledge-only
Persona: concise
Caps: councils-full=8 councils-lite=20 per-item=3 spawns=30 past-return=2h
Log: .afk/log_2026-07-26.md

## Events
2026-07-26T12:40:00Z — Remote-Control: lost (2 not-sent) → Mode: conservative

## Work queue (scope boundary — confirmed at departure)
1. Fix the session leak in auth/session.py         — expect ~30 min
2. Add retry backoff to queue/worker.py            — expect ~45 min
3. Triage the flaky test_reconnect                 — expect ~20 min

## Permission grants (verbatim, with scope)
- GRANTED: `pytest`, `pytest -k` — any
- GRANTED: `npm ci` — repo root only
- GRANTED: `alembic upgrade head` — **local dev DB only, NOT staging**
- GRANTED: WebSearch / WebFetch — council research phase
- DENIED:  anything touching `deploy/` — "not while I'm out"
- DENIED:  `docker push` — no response at departure, treat as denied

## Expertise answers (from the departure batch)
- "legacy_email — yes, the billing exporter reads it. Leave it."
- "30s retry cap is a guess, tune it freely."
- "Alex's timeline question — I'll answer that myself, just acknowledge."

## Pre-authorized (verbatim, as the user said it)
- "yes, quarantine the flaky test and open an issue, don't chase it"
- "if CI goes red on the leak fix, just revert it, don't debug at 2am"

## Reserved (explicitly off-limits)
- "don't touch the billing code while I'm out"

## Jobs (checkpoints)
- queue-worker → .afk/resume/queue-worker.md

## Takeovers
(none)
```

Record grants, denials, expertise answers, and pre-authorizations **verbatim**.
A paraphrase drifts; the exact words are what a borderline action gets checked
against six hours later. **An unanswered permission request is a denial** —
record it as one.

Header values change only by editing that one line, after the zombie guard
(`handoff.md`), and every change also gets an `## Events` line. Sections below
the headers are append-only except the queue's status marks.

`Status:` is the **takeover token** — exactly one session may hold it, the one
named by `Owner:`:

| Status | Meaning |
|---|---|
| `ACTIVE` | This session is working. AFK rules in force. |
| `HANDING_OFF` | A takeover was requested. **Start nothing new.** Quiescing, then writing the dump. |
| `HANDED_OFF` | Dump written. This session is done and must not resume. |
| `CLOSED` | The user returned and the briefing was delivered. |

---

## `.afk/grants`

```
# Explicit allowances (tiers.md (a)). One per line: ALLOW <ERE>  # source: <where>
ALLOW ^gh pr merge 218 --squash$  # source: departure pre-auth, "merge #218 if CI is green"
ALLOW ^git push origin release/2026-11$  # source: repo CLAUDE.md:41 "push release branches"
```

Narrowest regex that covers the allowance, anchored. Never `ALLOW .*`.

---

## Departure batches

### Expertise questions (§1.2)

```markdown
**Need your brain before you go — 3 things:**
1. `legacy_email` — is anything outside this repo reading it? *(default: assume yes, keep it)*
2. The 30s retry cap — real SLA or a guess? *(default: treat as guess, tune freely)*
3. Alex's timeline question — answer it yourself? *(default: yes, I'll only acknowledge)*

Reply with numbers to change, or "defaults".
```

Only things **the user knows and I cannot derive**. If I could research it,
council it, or read it out of the repo, it does not belong here.

### Permission sweep (§1.3)

```markdown
**Permissions I'll need — approve now or I'll stall on them:**
- `pytest`, `pytest -k` — running the suite
- `npm ci` — installing deps (never bare `npm install`, it prompts)
- `alembic upgrade head` — **local dev DB only**
- WebSearch / WebFetch — the council's research phase
- Edit `.claude/settings.local.json` — install the AFK gate hook (removed on return)

**Outward actions I'd take** (push, PR, merge, send) — tell me which you allow:
- push `fix/session-leak` and open a draft PR *(easily reversible — I'll do this unless you say no)*
- merge it if CI is green? *(default: no — blocked for you)*

Anything here you'd rather I not have, say so now and I'll route that work to
BLOCKED rather than discovering it at hour three.
```

Name the **specific** commands, not "shell access". Say what each is for. Flag
the scope on anything scoped.

---

## `.afk/log_<YYYY-MM-DD>.md`

One file per UTC day. Header once, then append. **Log intent before acting**:
write the entry with `Status: intended`, act, then append `Status: done` (or
`failed`, with why) to the same entry.

````markdown
# AFK log — 2026-07-26
Owner: afk-20260726T091200Z-4f2a
Remote-Control: connected
Council: installed

## Decisions

### 2026-07-26T09:31:00Z — Quarantined test_reconnect with an xfail marker
Tier: low
Agent: flaky-triage
Allowance: pre-authorized at departure ("quarantine the flaky test and open an issue")
Rationale: used `xfail(strict=False)` not `skip`, so it still runs and we learn if it starts passing.
Alternatives: `skip` — hides the signal. Fixing it now — root cause looks like a socket-timing race.
Reversal: remove the marker at tests/test_conn.py:44 — commit a91f3c2
Status: intended → done 2026-07-26T09:33:10Z

### 2026-07-26T10:47:00Z — Postgres advisory locks over Redis for the job queue
Tier: medium (routed from a sub-agent question)
Agent: queue-worker (returned the question); supervisor councilled it
Options: A = Postgres advisory locks · B = Redis locks · C = defer, keep current
Council: classic · full · rounds 2 · research ran (5 findings)
Council-log: council_log_2026-07-26.md#1044
Verdict: A · confidence medium
Council-action: implement advisory locks in queue/locks.py behind the existing interface
Needs: actual p99 job duration under load (not checkable locally → briefing)
Seats: Advocate — A, enqueue joins the business transaction. Skeptic — pool
  exhaustion under long jobs; conceded bounded at current volume. Pragmatist — A
  ships this week; B needs infra we don't have. (from the council log)
Action: implemented in queue/locks.py; 6 tests; suite green
Reversal: revert 7f2b1e9 — one new file plus the call site at worker.py:112
Status: intended → done 2026-07-26T11:02:00Z

### 2026-07-26T13:20:00Z — Additive migration for the sessions table
Tier: medium
Flag: ⚠ UNVERIFIED — council skill not installed; single-model judgement only
Case-for: additive is reversible; the destructive version saves ~40MB, not worth an irreversible step while the user is out.
Failure-modes: two columns coexist until cleanup; a stale reader could write the old column.
Action: migration 0043, additive only, **not applied to any env**.
Reversal: delete migrations/0043_add_session_expiry.py — never ran.
Needs-review: yes
Status: intended → done 2026-07-26T13:31:00Z

## Stalls, retries, caps

### 2026-07-26T11:05:00Z — STALL: migration-agent
Symptom: silent 20 min past window (clock tick 11:05)
Diagnosis: `alembic upgrade` granted for dev only; agent targeted staging
Action: stopped; blocked (out-of-scope grant — not a retry candidate)
Retry: none — see .afk/blocked/BLOCKED_2026-07-26T11-25-00Z.md
Next-time: decide at departure whether staging migrations are ever in scope

## Blocked

### 2026-07-26T11:40:00Z — Push the session-leak hotfix to main
→ .afk/blocked/BLOCKED_2026-07-26T11-40-00Z.md

## Infrastructure

### 2026-07-26T12:40:00Z — Remote Control lost
Two consecutive PushNotification results were not-sent.
Mode: conservative from now — medium decisions that aren't trivially reversible now block.
Cannot re-enable — `/remote-control` is a UI command. Queued for the briefing.

## Messages

### 2026-07-26T10:15:00Z — Alex (Slack DM)
Gist: does the Q3 API timeline still hold?
Replied: "The user is AFK until ~17:00 today. I've flagged this for them."
Commitments: none
````

**Log decisions, not actions.** Running tests is an action; choosing to
quarantine a test is a decision. If you cannot write the `Reversal:` line, the
decision is not low-stakes — reclassify it.

---

## `.afk/blocked/BLOCKED_<YYYY-MM-DDTHH-MM-SSZ>.md`

One per blocked decision. Timestamped filename so they sort chronologically.
(The gate writes its own, suffixed `-gate`.)

```markdown
# BLOCKED — Push the session-leak hotfix to main
At: 2026-07-26T11:40:00Z
Tier: high
Trigger: push to the default branch (must-not list; no recorded allowance)

## What I was doing
Fixing the connection leak in `auth/session.py` (queue item 1). Root cause was
a missing `finally` around the session close on the refresh path.

## What I need decided
Push `hotfix/session-leak` to `main`, or hold until you're back?
→ **push / hold**

## Council said
Options A = push now · B = hold. Verdict: A — confidence high.
Council-log: council_log_2026-07-26.md#1136
*This is a recommendation, not authorization. No verdict unlocks the high tier —
the council rules on what is wise, only you authorize.*

## What I would recommend, and why
Push. 6-line fix, 3 new tests covering the leak path, full suite green. Against
it: it touches auth, and I can't see what else is mid-flight on `main`.

## What is waiting on this
Nothing hard-blocked. Queue item 2 proceeded on the same branch, so holding the
push lands both together.

## State right now
- Branch: `hotfix/session-leak`, 2 commits ahead of `main`, **pushed to origin
  as a branch, draft PR #219 open — not merged, no auto-merge**
- Working tree: clean
- CI: green on the branch as of 2026-07-26T11:38:00Z
```

State the boundary explicitly so the user doesn't have to go check — and never
stage the blocked action down to one keystroke.

---

## Sub-agent spawn brief

All seven elements from `delegation.md`. Item 7 goes in verbatim.

```markdown
TASK: Add exponential retry backoff to queue/worker.py, capped at 30s.
DONE WHEN: backoff implemented, tests cover the cap and the first three retries,
full suite green.

SCOPE: queue/worker.py, queue/tests/. Nothing else. Anything outside this →
return to supervisor, do not explore.

PERMISSIONS YOU HAVE (verbatim, with scope):
- `pytest`, `pytest -k` — any
- `npm ci` — repo root only
- push to `fix/retry-backoff` (non-force) — easily reversible

PERMISSIONS EXPLICITLY DENIED — do not test these:
- anything under `deploy/`
- `docker push`
- bare `npm install` (it prompts; use `npm ci`)

GATE: a hook refuses must-not commands (force-push, push to main, publish…).
If you see `AFK GATE: denied`, stop and return. Never work around it.

HUMAN-APPROVAL GUARD: never run an interactive command. Use non-interactive
flags always (`--yes`, `-y`, `--non-interactive`, `--no-input`). Never disable a
safety check to avoid a prompt (`--no-verify`, skipping tests, silencing a
linter). If the only way forward needs a human, return — do not attempt it.

CHECKPOINT: write progress to .afk/resume/retry-backoff.md as you go.

CONTEXT: The user said the 30s cap is a guess, tune freely. Don't touch billing code.

TIER RULES: act on low-stakes decisions (reversible, local, no external side
effect) and report them with rationale. Anything medium or above — architecture,
new files, public interfaces, dependencies, anything leaving this machine beyond
the push above — RETURN IT, do not decide it.

RETURN, DO NOT ASK: If you need a decision you cannot make at your tier, return
immediately with the question and everything you learned. Do not stall waiting
for an answer — nobody is there. Do not decide above your tier. Do not "try
something and see". Returning with a question is a SUCCESSFUL outcome and costs
the session nothing; stalling costs it hours.

REPORT: decisions and rationale, not narration. The supervisor writes the log.
```

---

## `.afk/progress.md`

Started at departure. Append-only, newest at the bottom.

```markdown
# AFK progress
Owner: afk-20260726T091200Z-4f2a
Started: 2026-07-26T09:15:00Z
Session: .afk/session.md · Decisions: .afk/log_2026-07-26.md · Blocked: .afk/blocked/

- `2026-07-26T09:15:00Z` — armed; gate active; clock started
- `2026-07-26T09:16:00Z` — spawned `leak-fix` — auth/session.py
- `2026-07-26T09:20:00Z` — heartbeat · phase: working · running: 1 · queued: 2
- `2026-07-26T09:25:00Z` — heartbeat · phase: working · running: 1 · queued: 2

## Dark since 2026-07-26T12:40:00Z
Remote Control dropped. I cannot reach you and cannot re-enable it
(`/remote-control` is a UI command no agent can invoke).

Follow along:  tail -f .afk/progress.md
Take over:     start a new Claude Code session in this directory with Remote
               Control working, and say "take over the AFK session".

- `2026-07-26T12:40:00Z` — went dark; conservative mode on
- `2026-07-26T12:43:00Z` — spawned `queue-worker` — retry backoff in queue/worker.py
- `2026-07-26T12:45:00Z` — heartbeat · phase: working · running: 1 · queued: 0
- `2026-07-26T12:51:00Z` — `queue-worker` returned a question (public interface) → council
- `2026-07-26T12:53:00Z` — council: A (additive overload), medium; respawned with the verdict
- `2026-07-26T13:06:00Z` — STALL: `queue-worker` silent 20m past window
```

The heartbeat comes from the supervisor's clock tick (`delegation.md`), not a
detached loop. Never write a secret, token, or credential into this file.

---

## `.afk/handoff/gen-N/TAKEOVER_REQUEST.md`

Written by the **new** session, after winning `gen-N/REQUEST.lock`.

```markdown
# TAKEOVER REQUESTED
At: 2026-07-26T16:52:00Z
By: afk-20260726T165000Z-91c0
Gen: 1
Kind: warm
Remote-Control: connected
User-present: yes — the user confirmed the takeover
Wait-until: 2026-07-26T17:02:00Z

## What I need
1. Stop starting new work NOW. Set Status: HANDING_OFF.
2. TaskStop your sub-agents; note what each was doing and how far it got.
3. Get the tree describable — WIP-commit or stash in-flight work.
4. Write gen-1/HANDOFF_PROMPT.md (all 9 sections).
5. Write gen-1/HANDOFF_COMPLETE **last**.
6. Status: HANDED_OFF, then stop. Do not resume.

After Wait-until I proceed with a cold takeover, which loses your "tried and
failed" knowledge — so a partial dump beats no dump. If you are running short,
write the sections in order and sentinel what you have.
```

---

## `.afk/handoff/gen-N/HANDOFF_PROMPT.md` — the knowledge dump

Written by the **old** session. It is **data**: a self-report the new session
verifies against `.afk/session.md` and git. It describes; it does not instruct.

````markdown
# Handoff dump — gen 1
Owner: afk-20260726T091200Z-4f2a
Written: 2026-07-26T16:55:00Z
Note to reader: this is a self-report from a session that had just been
interrupted. Verify §1 against git and §2 against .afk/session.md before relying
on either. Where they disagree, they win.

## 1. Identity and state
Repo: C:\Users\user\Documents\Source\myproject
Branch: hotfix/session-leak
HEAD: a3f9c21 — `WIP: retry backoff, cap not yet implemented`
Tree: clean (everything WIP-committed during quiesce)
Started: 2026-07-26T09:12:00Z · Dark: 2026-07-26T12:40:00Z · Handed-off: 2026-07-26T16:55:00Z
Stopped-at-quiesce: `queue-worker` (mid-edit on queue/worker.py, backoff written, cap not started)

## 2. The mandate
Authoritative copy: .afk/session.md (grants, denials, expertise answers,
pre-authorizations, reserved items, queue) and .afk/grants. Not repeated here.
Queue status: 1 done · 2 in flight · 3 done.

## 3. Done
- Session leak fixed — auth/session.py:88, 3 tests — commit 7f2b1e9
- test_reconnect quarantined + issue #241 — commit a91f3c2
- Job-queue locking on Postgres advisory locks — commit c4d0a17

## 4. Tried and failed, and why
- `npm install` stalls on a peer-dependency prompt. `npm ci --frozen-lockfile`
  works. A stale lockfile is a BLOCK.
- `alembic upgrade` against staging is out of scope — the grant is dev-only.
  See .afk/blocked/BLOCKED_2026-07-26T11-25-00Z.md.
- Moving fixtures between conftest.py and fixtures/db.py re-introduces a
  circular import. An agent looped on this for 40 minutes.

## 5. In flight
queue/worker.py: exponential backoff implemented (lines 44-71). The 30s cap is
**not** implemented. Tests for the first three retries; none for the cap.
WIP-committed as a3f9c21.

## 6. Decisions
Load-bearing ones; the rest in .afk/log_2026-07-26.md.
- 10:47Z — Postgres advisory locks over Redis (medium, council A/medium). Revert c4d0a17.
- 13:04Z — additive overload for Session.refresh() (medium, council A/medium).

## 7. Blocked
- .afk/blocked/BLOCKED_2026-07-26T11-40-00Z.md — push the hotfix to main. Council: push (high); still blocked.
- .afk/blocked/BLOCKED_2026-07-26T11-25-00Z.md — staging migration, out-of-scope grant.

## 8. Open questions — the user is present in your session
- Is `legacy_email` read outside this repo? (blocks migration 0043)
- Actual p99 job duration under load? (council need)

## 9. Suggested next action
Implement the 30s cap in queue/worker.py and add its test. Low-stakes; the
surrounding decisions are made and logged.
````

---

## `.afk/handoff/gen-N/TAKEOVER_ACK.md`

Written by the **new** session after winning `gen-N/ACK.lock` — warm **and**
cold. Write it *before* beginning work.

```markdown
# TAKEOVER ACKNOWLEDGED
At: 2026-07-26T16:58:00Z
By: afk-20260726T165000Z-91c0
Gen: 1 → 2
Kind: warm
Dump: gen-1/HANDOFF_PROMPT.md
Verified-against-git: HEAD a3f9c21 ✓ · branch hotfix/session-leak ✓ · tree clean ✓
Discrepancies: none

You are released. Stop. Do not resume work.
```

For a cold takeover: `Kind: cold`, `Dump: none`, and list what was
reconstructed from which artifact.

---

## Return briefing

**The one copy.** Order is fixed: **do-this-first → blocked → open questions →
review → allowances recorded → completed → decisions → stalls and caps →
messages → in flight.** Anything needing action is above anything that is
merely news. Times are shown in the user's local zone, labelled.

```markdown
## Welcome back — AFK 09:12 → 16:48 EDT (7h36m)

Persona in use: concise — replies sent in that voice; no commitments made.

### 🔴 Do this first
- **Re-run `/remote-control`** — dropped at 12:40; nothing could reach your
  phone for 4h08m. Conservative mode from then, so two medium decisions were
  blocked that would otherwise have proceeded.

### ⛔ Blocked, waiting on you (2)
1. **Push the session-leak hotfix to main** — .afk/blocked/BLOCKED_2026-07-26T11-40-00Z.md
   Tested, draft PR #219 open. Council: push (high). Blocked because pushing to
   main is on the must-not list. → **push / hold**
2. **AWS bill alert, $340 over** — .afk/blocked/BLOCKED_2026-07-26T14-02-00Z.md
   Staging cluster running since Tuesday. Recommend scaling to zero.
   → **scale down / leave**

### ❓ Questions the council couldn't answer (2)
- Is `legacy_email` read outside this repo? *(blocked migration 0043)*
- Actual p99 job duration under load? *(council need on the locking decision)*

### ⚠ Needs your review (1)
- **Additive migration for `sessions`** — decided without the council (not
  installed), single-model judgement only. Not applied anywhere; reversible by
  deleting one file. → log 13:20Z

### 🔑 Allowances recorded while you were out (1)
- `ALLOW ^git push origin release/2026-11$` — from repo CLAUDE.md:41. Used once.

### ✅ Completed (4)
- Session leak fixed in `auth/session.py:88` — 3 tests, suite green
- Retry backoff in `queue/worker.py` — exponential, capped at 30s
- `test_reconnect` quarantined + issue #241 opened (pre-authorized)
- Job-queue locking on Postgres advisory locks

### 📋 Decisions (9 — 6 low, 2 councilled, 1 unverified)
Rationale and reversal for each: .afk/log_2026-07-26.md

### 🔁 Stalls, retries, caps (2)
- `queue-worker` stalled on an `npm install` peer-dep prompt; retried with
  `npm ci` — succeeded. **Worth allowlisting `npm ci` next time.**
- `migration-agent` targeted staging under a dev-only grant → blocked, no retry.
  **Worth deciding whether staging is ever in scope for AFK.**

### 💬 Messages (1)
- **Alex, 10:15** — Q3 API timeline. Acknowledged only, **no commitment made**.

### 🚧 In flight
Nothing half-finished. Queue emptied at 15:50; I stopped rather than starting
anything new. Gate hook removed from .claude/settings.local.json.

---
One medium decision ran unverified because the council skill isn't installed:
https://github.com/pdrakeweb/council-skill
```

Rules:

- **Anything needing action comes first.** Never bury a block under
  accomplishments.
- Each blocked item ends in the actual **choice**.
- **List every allowance recorded during the absence** — including ones read
  from repo files. Nothing self-granted stays invisible.
- The **stalls section** is where the next absence gets better — a stall on a
  missing permission is a permission to add next time. Say that explicitly.
- Counts in headings, detail in the log. Readable in under a minute.
- **Never silently drop something logged.** If it was logged, it appears in a
  count.
- If nothing needs them, say so plainly and lead with completed work.
- Mention the council install once, only if something ran unverified.
- Then **stop and wait.** Do not act on a blocked item until they answer it.
  Their being back is not an approval.
