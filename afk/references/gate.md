# The AFK gate — a hook backstop for the must-not list

The tier policy (`tiers.md`) is enforced by the supervisor's judgement. But
sub-agents inherit Bash, git and MCP, and a worker that mis-tiers a task can run
`git push --force` before the supervisor ever sees it. The gate is a
**PreToolUse hook** that refuses the must-not commands it can recognise, for
every Bash tool call in the project — supervisor and workers alike.

It is a **backstop, not the policy.** It cannot read intent, cannot see MCP
sends or payments, and pattern-matches shell text. The supervisor still tiers
every decision; the gate catches the mis-tiered ones that reach a shell.

It only **narrows**. It can refuse a tool call that would otherwise run; it
never allows anything the session's permissions would not. That keeps it inside
the invariant "never widen permissions".

## What it blocks

`afk/scripts/afk_gate.sh` (POSIX sh) denies, unless an `ALLOW` line in
`.afk/grants` matches the command:

- `git push` with `--force`, `-f`, `--force-with-lease`, `--mirror`, or a
  `+refspec`;
- `git push` to the default or a protected branch — explicit refspec, `HEAD`,
  `--all`, or no refspec while on a protected branch;
- `git push --delete`, `-d`, `:refspec`, and tag pushes (`--tags`,
  `refs/tags/…`);
- `gh pr merge` (the base may be protected — allow specific merges via grants);
- `npm` / `pnpm` / `yarn publish`, `cargo publish`, `twine upload`,
  `gh release create`;
- any `deny: <ERE>` line in `.afk/gate.conf` — put the project's prod deploy
  commands here at departure.

Protected branches: `main`, `master`, `origin/HEAD`'s target, and any
`protected: <glob> …` line in `.afk/gate.conf`.

On a deny it writes `.afk/blocked/BLOCKED_<ts>-gate.md`, appends a line to
`.afk/progress.md`, and exits 2 — Claude Code shows the agent the reason. A
worker that hits it returns to the supervisor, which logs the block like any
other.

## `.afk/grants` — recorded explicit allowances

One allowance per line, an extended regex matched against the whole command,
then two spaces and the source:

```
ALLOW ^gh pr merge 218 --squash$  # source: user at departure, "merge #218 if CI is green"
ALLOW ^git push origin release/2026-11$  # source: repo CLAUDE.md:41 "push release branches"
```

Rules:

- **Only the supervisor writes it**, and only to record an allowance under
  `tiers.md` (a). Every line cites its source. Write the narrowest regex that
  covers the allowance — anchored, specific. `ALLOW .*` is never valid.
- The return briefing lists every line added during the absence, so a
  self-granted widening cannot stay invisible.
- A condition in the allowance ("if CI is green") is the supervisor's to check
  before running the command; the regex cannot.

## Install — at departure (SKILL.md §1.8)

1. `mkdir -p .afk/gate` and copy `afk/scripts/afk_gate.sh` to
   `.afk/afk_gate.sh` (a stable path the hook can name). `chmod +x` it.
2. Write `.afk/gate.conf` with any `protected:` and `deny:` lines the project
   needs (ask in the permission sweep if prod deploy commands exist).
3. Read `.claude/settings.local.json` (create `{}` if absent). Save the original
   bytes to `.afk/gate/settings.local.json.orig` (or record `absent`). Add this
   entry to `hooks.PreToolUse`, preserving everything already there:

   ```json
   {
     "matcher": "Bash",
     "hooks": [
       { "type": "command",
         "command": "sh \"$CLAUDE_PROJECT_DIR/.afk/afk_gate.sh\"" }
     ]
   }
   ```

4. Record in `.afk/gate/installed`: `at:`, `file: .claude/settings.local.json`,
   `added: hooks.PreToolUse[<index>]`, `orig: <path or absent>`.
5. **Self-test** (below). Record the result in `.afk/session.md` as
   `Gate: active | inactive (<why>)`.

The settings edit happens while the user is present, so any permission prompt
for it lands while they can answer it.

## Self-test — never assume the hook is live

Whether Claude Code reloads `settings.local.json` mid-session, and whether the
hook fires for sub-agent tool calls, are **unverified (~70%)**. So test both:

1. Supervisor runs, in Bash:

   ```bash
   true afk-gate-selftest || git push --force origin afk-gate-selftest
   ```

   `true ||` means the push can never execute, whatever happens. If the hook is
   live it denies the call with `AFK GATE SELFTEST: denied as expected` and
   writes `.afk/gate/selftest.ok`. If the call simply succeeds, the hook did
   not fire.
2. Spawn one throwaway sub-agent whose whole brief is to run the same command
   and report the output verbatim. Same reading.

Outcomes:

| Supervisor | Sub-agent | Record | Effect |
|---|---|---|---|
| denied | denied | `Gate: active` | Normal tiers |
| denied | ran | `Gate: supervisor-only` | **Conservative mode** for the absence; workers get no must-not work |
| ran | — | `Gate: inactive` | **Conservative mode** for the absence; say so in the "Go" line |

If the hook is inactive because settings were not reloaded, the user can fix it
in seconds while present (restart the session or approve the hook). Offer that
once; do not insist.

## Remove — at return (SKILL.md §9) and on handoff

1. Read `.afk/gate/installed`. Remove **exactly** the entry it records from
   `hooks.PreToolUse` — nothing else. If the original was `absent` and the file
   now holds only that entry, delete the file.
2. Compare the result with `.afk/gate/settings.local.json.orig`. If anything
   else differs (someone edited settings during the absence), leave their edit,
   remove only the gate entry, and mention it in the briefing.
3. Leave `.afk/` in place (it is excluded from git) — it is the record.

On a takeover the gate stays installed: the new session inherits it, records
`Gate:` in its own `session.md`, and removes it at return.

## Limits — say these plainly

- Pattern matching on shell text. A command built in a variable, run through a
  script file, or wrapped in another interpreter can slip past. The supervisor's
  tiering is the policy; this catches the plain cases.
- **No MCP coverage.** Email sends, chat messages, payments, and API writes
  through MCP tools are not gated — those stay policy-only (`tiers.md`).
- A worker could edit `.afk/grants`. The briefing's list of grants added during
  the absence is the check on that.
- No JSON parser? The script falls back to matching the raw hook event text,
  which can over-block but not under-block.
