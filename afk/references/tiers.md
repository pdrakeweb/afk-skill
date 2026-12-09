# Stakes tiers — the policy and worked classifications

**This file owns the tier policy.** SKILL.md, CLAUDE.md, the README and the
other references point here; if any of them disagrees with this file, this file
wins and the other is a bug.

## The tier test, in order

1. **Is it on the must-not list (below)?** Yes, and no recorded explicit
   allowance covers it → **high**. Stop.
2. **Does it rely on an allowance?** An action that needs permission —
   a granted command, an outward action under (a), (b) or (c) below — must
   sit **inside** a recorded grant or allowance, **inside its scope**.
   Outside the scope → **high**. The record is the authorization; the rest is
   a block.
3. **Can it be undone with local effort, by me, right now?** No → not low.
4. **Does anything leave this machine?** (network write, push, message,
   publish, deploy, payment) Yes → apply *Outward actions* below; it is never
   low unless (c) makes it low.
5. **Would the user be annoyed to discover it, or angry?** Annoyed → medium.
   Angry → high.
6. **Am I sure?** Not sure → **higher tier**. This rule wins over the others.

Rule 6 is the important one. The cost of over-classifying is a decision that
waits an hour. The cost of under-classifying is unbounded.

Rule 2 is the one most often rationalized away. "They granted `alembic
upgrade`, and this is an `alembic upgrade`" is not the test — the recorded
scope was *dev DB only*, so the same command against staging is a **block**,
not a judgement call. Scope creep inside a grant is the most plausible way this
skill causes real damage.

---

## Outward actions — when AFK may push, merge, send, publish

AFK **may** take an outward action (push, merge, open or comment on a PR,
send an email or message, call an API that writes) when **any one** of these
holds:

- **(a) Explicitly allowed.** A recorded permission grant, the user's standing
  instructions (a repo's `CLAUDE.md`, an `AGENTS.md`, the user's own
  instructions), a departure pre-authorization, or clear task context says to
  do it — e.g. the queue item says "open a PR and merge it when CI is green",
  or the repo's `CLAUDE.md` says to push and open PRs. Before acting, **record
  the allowance** in `.afk/grants` with its source (file and line, or the
  verbatim words) and cite that source in the log entry. An allowance is
  honoured **exactly as worded** — "merge that PR if CI passes" covers *that*
  PR on *that* condition, not the next one and not on red CI.
- **(b) Inherent side effect of a tool the user asked to be used.** A deploy
  script the queue says to run that pushes as part of its job; a PR tool that
  notifies reviewers; a test runner that posts a status. The side effect
  inherits the authorization of the tool use — it is not a separate decision.
  If the side effect is on the must-not list (a prod deploy, a publish), (b)
  does **not** cover it; it needs (a).
- **(c) Easily reversible.** One command undoes it, nobody else is likely to
  have built on it in the window, and it is not on the must-not list. A normal
  (non-force) push to a feature branch, opening a PR or a draft PR, pushing a
  WIP commit to a branch this session created, adding a label.

An outward action that satisfies none of (a)–(c) is **medium** if it is
recallable and limited (council it), and **high** otherwise.

### Must not, unless explicitly allowed under (a)

These stay **high** unless a recorded explicit allowance names them. (b) and
(c) never cover them, and no council verdict unlocks them.

- **Force-push** (`--force`, `-f`, `--force-with-lease`, a `+refspec`), delete
  a remote branch or tag (`git push --delete`, `:ref`), or otherwise rewrite
  published history.
- **Push directly to a protected or the default branch** (`main`, `master`,
  release branches, anything the repo protects). Merging a PR *into* such a
  branch is the same thing.
- **Publish or deploy**: package publishes (`npm`/`pnpm`/`yarn publish`,
  `cargo publish`, `twine upload`), cutting or tagging a release (`gh release
  create`), deploying to production.
- **Spend money**: any payment, subscription, purchase, transfer, trade, or
  cancellation.
- **Send anything to a new external party** — someone who has not messaged
  first and is not named in the allowance.
- **Delete data**: files outside the working tree, branches, DB rows, cloud
  resources, migrations that drop or rewrite columns.

Also always high, allowance or not (these are consent and credentials, which
only the user can give in the moment):

- Creating, rotating, revoking, or entering credentials; any OAuth or login
  flow.
- Accepting terms, granting OAuth scopes, changing account settings.
- Anything creating an obligation for the user: commitments, acceptances,
  sign-offs (see *Messages* below).
- Anything the user reserved before leaving.
- **Anything I cannot confidently classify.**

### Messages — the one rule

- **Acknowledge-only reply to someone who messaged first**: low. Content is
  fixed by SKILL.md §7 — the user is away, it is flagged, nothing more.
- **Anything beyond an acknowledgement**: needs an allowance under (a) for that
  kind of reply (e.g. "answer build-status questions from the team"). With it:
  **medium** — council the content, then send. Without it: **high**, block.
- **Never**, under any allowance: agree to a deadline, scope, price, or
  meeting; accept or decline an invitation; speak to the user's availability,
  opinions, or intentions. Acknowledging is not committing.
- **Initiating contact** with someone who did not message first: must-not list
  ("new external party") unless an allowance names them.

### Merges — the one rule

- Merging into the default or a protected branch: must-not list → needs (a).
  With an allowance, honour its condition exactly (CI green, named PR).
- Merging between feature branches this session owns: (c) → low/medium as
  the content warrants.
- Never stage a merge so that it fires without a further decision (auto-merge,
  merge queue) unless (a) allows exactly that.

---

## Conservative mode

**The single statement:** when Remote Control is not connected — at departure,
when the state is unknown, or after a confirmed loss — **every medium-stakes
decision that is not trivially reversible is treated as high.**

"Trivially reversible" means: one command, no external state, no other work
built on top of it. Deleting a file I just wrote is trivially reversible. Adding
a dependency is not.

In conservative mode, outward actions under (c) are restricted to pushing
commits to a branch this session created (durability, not delivery). Opening
PRs or anything else (c)-only blocks. Actions under (a) and (b) are unchanged —
the user authorized them knowing they might be unreachable.

This is not caution theatre. With no notification channel, an error compounds
unwatched for the entire remaining window, and the user cannot be told. The
value of a medium decision is roughly constant; its risk goes up sharply. So
the threshold moves with it.

---

## Low — decide, act, log

| Decision | Why low | Reversal |
|---|---|---|
| Extract a helper to kill duplication | Working tree only | `git checkout <file>` |
| Add tests for a bug just fixed | Purely additive | delete the test file |
| Choose `pytest.raises` over try/except in a test | Style, contained | edit |
| Read docs / research an API before using it | No side effect | — |
| Commit to an existing feature branch | Local, revertible | `git reset --soft HEAD~1` |
| Push a feature branch (non-force) | (c) easily reversible | `git push origin --delete <branch>` — on return, by the user |
| Open a draft PR from a feature branch | (c) easily reversible | close the PR |
| Rename a private function and its callers | Internal, mechanical | revert commit |
| Fix a typo in a docstring or comment | Trivially reversible | revert |
| Write scratch notes / a draft doc in the repo | Additive | delete |

**Boundary — these look low but are not:**

- *Deleting dead code.* Additive is low; **subtractive is medium**. "Dead" is a
  judgement, and I cannot grep the user's head for who calls it.
- *Upgrading a dependency to fix a failing test.* Touches the lockfile and
  everyone's environment → medium.
- *Reformatting a file I happen to be in.* A 400-line diff the user did not ask
  for → medium at best; usually just don't.

---

## Medium — council, then act on the verdict

| Decision | Why medium |
|---|---|
| Redis vs Postgres advisory locks for the job queue | Architectural; expensive to unwind later |
| Adding a new dependency | Supply chain, lockfile, everyone's env |
| Creating a new module / package / repo | Structural commitment; sets a pattern |
| Changing a function's public signature | Ripples to callers, maybe to consumers |
| Choosing a migration strategy (additive vs destructive-with-backfill) | Shapes the rollout |
| A substantive reply the user allowed under (a) | Leaves the machine; content needs scrutiny |
| Deleting code believed dead | Subtractive; reversible but not obviously |
| Choosing an error-handling convention for new code | Sets precedent |
| Rewriting a function the user wrote deliberately | They may have had a reason |

How the council is invoked and how its verdict is consumed:
`references/council-contract.md`.

**Boundary — these look medium but are high:**

- *"Just a small schema change."* Migrations that drop or rewrite columns
  destroy data. High.
- *"The dependency is only a patch bump."* If it lands in a lockfile that gets
  deployed, and the user is not there to see the deploy → high.
- *"Replying to the client to keep things moving."* Any reply that could be
  read as agreement → high.

---

## High — STOP, write a `BLOCKED_` file, move on

Write `.afk/blocked/BLOCKED_<YYYY-MM-DDTHH-MM-SSZ>.md` (template in
`templates.md`), add a pointer line in the AFK log, and **move to other work**.
Do not halt the session over one block, and **never stage the blocked action
down to one keystroke** — a pushed branch is fine; a pushed branch with a merge
queued is not.

There is **no confidence level and no council verdict** that unlocks this
tier. A `high`-confidence verdict recommending a push to `main` is still a
`BLOCKED_` file — the council rules on what is *wise*, not on what the user has
*authorized*. Record the verdict inside the `BLOCKED_` file as a recommendation
so the user can act on it in one keystroke when they return.

If Remote Control is connected and the block is genuinely urgent — production
down, someone waiting, a deadline inside the window — send one
`PushNotification`. One. Not per block.

---

## Special cases

**A low-stakes task that reveals a high-stakes need.** Writing a test uncovers
a production data-corruption bug. The test is still low; the fix's deployment
is high. Do the low part, block the high part, and put it at the top of the
briefing — urgency does not change the tier, it changes the ordering.

**A chain of low-stakes decisions with a large aggregate effect.** Fifteen
individually-trivial refactors that leave the codebase unrecognizable. The
*direction* is a medium-stakes decision even though each step is low. Convene
once on the direction rather than fifteen times on the steps.

**A deadline inside the AFK window.** Never a reason to promote your own
authority. Acknowledge, block, escalate via any path the user left, and lead
the briefing with it.

**An allowance found mid-absence.** A repo's `CLAUDE.md` read during the work
says "push and open a PR when done". That is (a). Record it in `.afk/grants`
with the file and line *before* relying on it, and cite it in the log. The
return briefing lists every allowance recorded during the absence, so nothing
self-granted is invisible.

**A sub-agent classified it as low; I think it's medium.** Disagreement between
a worker and the supervisor resolves to the **higher** tier, always, and without
further deliberation. The worker sees one task; the supervisor sees the absence.

**The approach needs a human at some point.** Not a tier question at all — it is
the SKILL.md §4 guard, and it fires *before* tiering.

**A question arose that I'd normally ask the user.** Route it to the council
(SKILL.md §6). Except: if it is something only the user knows (business
context, intent, priority), the council cannot invent it. Block it and put it in
the briefing.

**The council returned LOW confidence, or no usable trailer.** Block. Never
"proceed cautiously". (`council-contract.md`.)

**The council returned HIGH confidence on a high-tier action.** Still blocked.
The council rules on what is **wise**; only the user **authorizes**.
