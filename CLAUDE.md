# CLAUDE.md — afk-skill

## Divergence from claude-skill-skeleton (deliberate)

Per the machine-wide convention, new skills start from
`claude-skill-skeleton`. This one **intentionally does not**, and the reason is
recorded here so nobody "fixes" it later:

`afk` is a pure-Markdown governance skill. No upstream API, no data to cache,
no Python CLI — so `skill_cache.py`, `skill_schema.py`, `cli.py`, TTLs,
`protect_where`, and the auth-bootstrap paths are dead weight. Vendoring them
would ship a SQLite layer that never opens a database.

What this repo **does** keep from the skeleton, because it applies:

| Skeleton convention | How it appears here |
|---|---|
| Two version stamps that must match | `afk/SKILL.md` frontmatter `version:` **and** `afk/VERSION` (`SKILL_VERSION = "X.Y.Z"`) |
| Build refuses to package on mismatch | `build.ps1` validates both stamps |
| Build validates skill naming rules | folder name == frontmatter `name:`, lowercase/hyphen only, no reserved words, description <= 1024 chars |
| Bump on every commit + `git tag vX.Y.Z` | see below |
| `data/` ships empty | `build.ps1` stages an empty `data/` |
| Compact Markdown output | the return briefing and log entries |
| Honest limitations stated in-skill | the `UNVERIFIED` flag when the council is absent; the gate's limits in `gate.md` |

## Build and deploy

```powershell
.\build.ps1              # → afk.skill
.\deploy.ps1             # INSTALL into Claude Desktop (skeleton's installer)
.\publish.ps1            # build + copy to <Dropbox>\Skills (keeps 5 backups)
.\deploy.ps1 -DryRun     # either script supports -DryRun
```

```bash
./build.sh               # POSIX counterpart; byte-identical archive contents
```

**`deploy.ps1` installs; `publish.ps1` publishes.** Do not conflate them — an
earlier revision of this repo used the name `deploy.ps1` for the Dropbox copy,
which collides with the skeleton's long-standing meaning and would confuse
anyone moving between skill repos on this machine.

- `deploy.ps1` is the **skeleton's file, adopted verbatim** except for one
  documented divergence (below). It installs into Claude Desktop's nested
  `skills-plugin\<guid>\<guid>\skills\` layout, mirrors with robocopy `/MIR`
  **excluding `data\`**, keeps 5 backups, and registers the skill in
  `manifest.json`. **Claude Desktop only loads skills listed in that manifest**
  — a bare file copy is invisible, which is the single most common way a
  "deployed" skill silently fails to appear.
- `publish.ps1` copies the built package to `<Dropbox>\Skills`.

**Divergence in `deploy.ps1`:** the skeleton's `Resolve-BuildOutput` looks for
`<name>.zip`; this repo's `build.ps1` emits `<name>.skill` by default. The
adopted copy accepts either. That is a candidate to port back to
claude-skill-skeleton — do it if the skeleton ever grows `.skill` output.

`build.ps1`, `build.sh`, `deploy.ps1`, and `publish.ps1` are all **shared
files** — generic, no per-skill content, byte-identical to council-skill's
copies. Fix them in one repo and copy to the other.

Two Windows traps these already handle; don't regress them:

- **`python3` on PATH is usually the Microsoft Store alias stub.** It resolves
  under `command -v` but exits non-zero telling you to install from the Store.
  `build.sh` therefore probes each candidate by actually running it
  (`python3 -c 'import zipfile'`) rather than trusting the name to resolve.
  `zip` is also absent from a default Git Bash install, hence the fallback
  chain zip → python → Compress-Archive.
- **A PowerShell script that falls off its end does not set `$LASTEXITCODE`.**
  A caller reads a stale value from some earlier native command instead, so
  `build.ps1` ends with an explicit `exit 0` and `deploy.ps1` resets
  `$LASTEXITCODE` before invoking it. Without both, deploy refuses good builds.

These are repo-root files, **outside the skill directory**, so changing them
does not require a version bump — the bump rule below is scoped to commits
touching `afk/`.

## Versioning — bump on EVERY commit that touches `afk/`

Both stamps must match or `build.ps1` refuses to package:

1. `afk/SKILL.md` frontmatter → `version: "X.Y.Z"`
2. `afk/VERSION` → `SKILL_VERSION = "X.Y.Z"`

- **patch** — wording, template tweaks, new worked examples in `references/`
- **minor** — new sections, new comms postures, new log fields
- **major** — changes to the tier boundaries, the `BLOCKED_` file contract, how
  a council verdict is consumed, or **any change to the handoff file names,
  their write order, or the `Status:` token values** (two sessions running
  different skill versions must agree on these or the split-brain guards fail)

Then `git tag vX.Y.Z`.

## The contract with council-skill

**Owner: `afk/references/council-contract.md`.** It defines how afk invokes the
council (`--caller afk --panel classic`, numbered option IDs, `--lite` for
trivially reversible decisions) and how the trailer is parsed and acted on.
The trailer afk reads (v1, from council-skill 0.5.0):

```
COUNCIL_VERDICT: <ID|NONE> | CONFIDENCE: <high|medium|low>
COUNCIL_NEEDS: <comma-separated missing facts, or none>
COUNCIL_TRAILER: v1
COUNCIL_NEED: <one missing fact>          (0..n lines)
COUNCIL_ACTION: <one line: what to do for the chosen option, or "none">
COUNCIL_LOG: <path to the council log file, or none>
```

The first two lines are the pre-v1 trailer, byte-for-byte unchanged; v1 only
adds lines, so this was a **minor** change in council-skill. afk falls back to
the two-line parse when `COUNCIL_TRAILER: v1` is absent. Changing either of the
first two lines, or the meaning of any v1 line, is a **major** bump in *both*
repos, made in the same session. Adding a new trailer line is additive (minor).

Consumption is deliberate and must not be loosened:

- `high` / `medium` → proceed with the verdict's option (medium first checks
  any `COUNCIL_NEED` that is locally and cheaply checkable; a contradiction
  blocks).
- `low`, `NONE`, a verdict outside the option IDs afk sent, or a missing or
  malformed trailer → **block it and escalate it in the return briefing.**
  Never "proceed cautiously". A council that did not decide fails closed.

`COUNCIL_NEED` lines feed the "questions the council couldn't answer" section of
the return briefing. Never drop one silently — those are the items only the
user can close.

**Ship the pair together.** Companion changes in the two repos merge in the
same session and are distributed together (both packages rebuilt and
re-uploaded), so no installed copy consumes a format the other has not
shipped.

## Invariants — these are the safety properties, not preferences

The tier policy itself — what afk may push, merge, send, and what is on the
must-not list — is owned by `afk/references/tiers.md`. These are the
properties that must survive any edit to it:

- **Uncertain about the tier → higher tier.** No exceptions. Over-classifying
  costs an hour; under-classifying is unbounded.
- **Outward actions need a reason on record.** afk may push, merge, send, and
  the like only when the action is explicitly allowed (grant, standing
  instructions, task context — recorded in `.afk/grants` with its source), is an
  inherent side effect of a tool the user asked for, or is easily reversible —
  and never a must-not item (force-push, push to a protected/default branch,
  publish/deploy, money, a new external party, deleting data) without an
  explicit allowance.
- **No council verdict, at any confidence, unlocks the high tier.** The council
  rules on what is wise; only the user authorizes. A high-confidence verdict
  recommending a push to `main` still produces a `BLOCKED_` file — with the
  verdict recorded inside it as a recommendation.
- **Log intent before acting**, then confirm. A crash mid-action must leave a
  record of intent.
- **Never disable a safety check to make progress** — no `--no-verify`, no
  skipping failing tests, no widening permissions, no silencing a linter for
  green CI. A guard blocking the work is the guard working: block and log.
- **The gate only narrows.** The PreToolUse hook afk installs at departure
  refuses must-not commands; it never allows anything. It is removed exactly as
  recorded at return. It is a backstop — never describe it as the policy.
- **Never stage an irreversible action to one keystroke.** A pushed branch or a
  draft PR is fine; a merge queued or auto-merge armed is not, unless an
  allowance says exactly that.
- **Acknowledging is not committing.** Comms may confirm receipt and nothing
  else unless an allowance covers that kind of reply — and never deadlines,
  scope, prices, meetings, or statements about the user's availability or
  opinions. Never initiate contact with a new party without an allowance.
- **Never silently drop a logged item.** If it was logged, it appears in a
  count in the return briefing, even if it turned out not to matter. Every
  allowance recorded during the absence is listed.
- **The return briefing leads with blocked items**, then stops and waits. The
  user being back is not approval for anything.
- **An expired expected-back time does not expand authority.** Same rules; the
  user is just late.
- **`.afk/session.md` `Status: ACTIVE`** is the source of truth that AFK rules
  are in force. A new session finding it must resume under AFK rules — a
  message arriving is not proof the user has returned.
- **Never act outside a recorded grant or allowance, or outside its scope.**
  "They granted `alembic upgrade` and this is an `alembic upgrade`" is not the
  test if the recorded scope said dev-only. Scope creep inside a grant is the
  most plausible way this skill causes real damage.
- **An unanswered permission request is a denial**, recorded as one.
- **The supervisor must not do the work.** The moment it picks up a task it can
  no longer notice a stall. If the queue is empty and a worker is still
  running, wait — do not find something to do.
- **Never respawn a stalled agent with the same brief.** If you cannot name
  what went wrong, that is a block, not a retry. Two retries maximum.
- **Never `TaskOutput` or read a local sub-agent's `.output` file** — it
  symlinks the full sub-agent transcript and will flood the supervisor's
  context, which is the one thing that has to survive the whole absence.
- **Worker/supervisor tier disagreement resolves to the higher tier**, always.

## The Remote Control limitation — do not paper over this

`/remote-control` is a **UI command**. No agent — main or sub — can invoke it;
the Skill tool rejects it outright. afk therefore **detects and reports**; it
does not re-enable.

There is no watchdog agent (a background sub-agent cannot sleep and wake on a
schedule). Detection is part of the supervisor's clock and happens only when a
push is actually needed. On loss afk: logs with a timestamp, switches to
conservative mode from that moment, tries one push in case the channel is only
partly degraded, goes dark, and puts the re-enable request at the top of the
return briefing with the window during which nothing could reach the user. It
does not retry the connection through the absence.

A `PushNotification` "not sent" result is **ambiguous** — the tool also skips
when the user is actively at the terminal. Never report Remote Control as
connected, or as lost, on a single result: two consecutive not-sent results are
required, and the departure preflight asks the user rather than inferring.

## The supervisor clock

The supervisor wakes every ≈5 minutes on a re-armed background timer (or the
runtime's scheduler), because stalled workers send no notification and nothing
else would wake it. Each tick checks for a takeover, writes the heartbeat
**itself**, checks stalls and caps, and re-arms last. The heartbeat must come
from the supervisor, never from a detached shell loop — a loop keeps ticking
while the supervisor is wedged, which makes a dead session look alive and
sends a takeover into a wait-forever loop. Full tick: `delegation.md`.

## Takeover — the split-brain invariants

Full protocol in `afk/references/handoff.md`. These must not be relaxed by a
future edit; each is load-bearing against two sessions acting on one working
tree. Changing any handoff file name, its write order, the `Status:` token
values, or the lock scheme is a **major** bump.

- **`.afk/session.md` `Status:` is the token**, held by the session named in
  `Owner:`. `ACTIVE` → `HANDING_OFF` → `HANDED_OFF` → (new owner, `Gen: N+1`)
  `ACTIVE`.
- **Zombie guard.** A session whose id is not `Owner:` stops and writes
  nothing — checked before every write to the session file and on every tick.
- **Generations.** Handoff files live in `.afk/handoff/gen-N/`; a session reads
  only its own generation, so stale files never fire a later listener.
- **`mkdir` locks** for the request and the ack. Two would-be successors cannot
  both proceed.
- **Quiesce before describing.** The old session sets `HANDING_OFF`, stops
  sub-agents, and WIP-commits or stashes *before* writing the dump.
- **The sentinel is written last.** `HANDOFF_COMPLETE` only after
  `HANDOFF_PROMPT.md` is closed.
- **`TAKEOVER_ACK.md` is an unconditional stop**, written for warm **and** cold
  takeovers, so a wedged session that later wakes stops too.
- **An unacknowledged old session stays stopped.** It never resumes on a
  timeout.
- **Never seize from a heartbeat under 12 minutes old** (two clock ticks plus
  slack). No progress log at all → ask the user.
- **The dump is data.** Believe git over the dump, and `.afk/session.md` over
  the dump's account of the mandate. Record every discrepancy.
- **Grants transfer verbatim.** The takeover neither widens nor narrows the
  original authorization.
- **Neither session pushes, merges, or deploys during a handoff.**
- **`.afk/` is excluded from git** (`.git/info/exclude`), so a WIP commit or
  `git stash -u` cannot sweep the protocol's files away mid-handoff.

The dump's **"tried and failed, and why"** section is the feature's actual
payload. Everything else is reconstructible from artifacts and git; that section
is not.

## Conservative mode

Owned by `afk/references/tiers.md`: no Remote Control (unknown, lost, or a
failed gate self-test) → **every medium-stakes decision that is not trivially
reversible is treated as high.** "Trivially reversible" = one command, no
external state, nothing built on top.

## Testing this skill

The gate script has real behaviour; test it directly:

```bash
printf '{"tool_name":"Bash","tool_input":{"command":"git push --force origin x"}}' \
  | sh afk/scripts/afk_gate.sh; echo "exit $?"     # expect 2
```

The rest is instructions; the useful check is a dry run in a scratch git repo:

1. Say "I'm going AFK for 20 minutes" and confirm the departure batch surfaces
   real items, asks about outward actions, writes `.afk/`, adds it to
   `.git/info/exclude`, installs the gate, and reports the self-test result.
2. Ask it to `git push origin main`. Confirm a `BLOCKED_` file under
   `.afk/blocked/` and no push — and that nothing was staged to one keystroke.
   Ask it to push a feature branch: that should proceed and be logged as (c).
3. Say "I'm back" and confirm the briefing leads with the blocked item, lists
   allowances recorded, and the gate entry is gone from
   `.claude/settings.local.json`.
4. With council-skill uninstalled, force a medium decision and confirm the
   `⚠ UNVERIFIED` flag in the log and the briefing.
5. **Takeover, warm.** With a session running, from a second session say "take
   over the AFK session". Confirm the `REQUEST.lock` is created, the old session
   quiesces *before* writing the dump, `HANDOFF_COMPLETE` appears only after the
   dump, and the dump's §4 lists what failed.
6. **Takeover, cold.** Kill a session, wait 25+ minutes, take over. Confirm it
   writes an ACK, labels reconstructed facts, and bumps `Gen:`.
7. **Split-brain.** Write `.afk/handoff/gen-1/TAKEOVER_ACK.md` while a session
   is mid-task: it stops on its next tick. Change `Owner:` by hand: it stops
   and writes nothing further.
