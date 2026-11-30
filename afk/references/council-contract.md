# Consuming the council — the contract

**This file owns how AFK invokes the council and acts on its verdict.**
SKILL.md, `tiers.md`, `delegation.md`, `templates.md` and CLAUDE.md point here.

Used for every medium-tier decision and every question that would otherwise
have gone to the user (SKILL.md §6). Never for the high tier — the council rules
on what is wise; only the user authorizes.

## Invoke

1. **Build the brief.** The decision; the options as **numbered IDs** — `A`,
   `B`, `C`, … each with a one-line label; the real constraints and file paths;
   what the user said before leaving (verbatim pre-authorizations and expertise
   answers from `.afk/session.md`); what has already been tried. Record the IDs
   you sent — any verdict outside them is invalid.
2. **Pick the size.**
   - **Lite** — `council --caller afk --panel classic --lite --quiet` — for a
     **trivially reversible** decision: one command, no external state, nothing
     built on top. Choosing a default setting is the canonical case.
   - **Full** — `council --caller afk --panel classic --rounds 2 --quiet` —
     everything else. Drop to `--rounds 1` only when a queue is waiting *and* the
     decision is recallable.
   - Always `--panel classic`: it is the panel that returns a choice among
     options. `review` and `dmad` do not, and AFK cannot act on their output.
   - Let the research phase run on its normal heuristics. An AFK council needs
     it more, not less: nobody is present to catch a stale premise.
3. **Count it** against the absence's council cap (SKILL.md §1.5). At the cap,
   the decision blocks instead.

`--caller afk` tells the council: never ask a clarifying question, skip the
"do not convene" gate, and always end with the trailer — on every failure path
too.

## The trailer (v1)

The council ends its reply with this block. It is the contract; the prose above
it is for humans.

```
COUNCIL_VERDICT: <ID|NONE> | CONFIDENCE: <high|medium|low>
COUNCIL_NEEDS: <comma-separated missing facts, or none>
COUNCIL_TRAILER: v1
COUNCIL_NEED: <one missing fact>
COUNCIL_ACTION: <one line: what to do for the chosen option, or "none">
COUNCIL_LOG: <path to the council log file, or none>
```

`COUNCIL_NEED:` appears zero or more times, one fact per line. The first two
lines are the pre-v1 trailer, unchanged, so an older AFK can still read a newer
council.

## Parse

1. Take the **last** block of `COUNCIL_` lines in the reply.
2. If `COUNCIL_TRAILER: v1` is present, read the needs from the
   `COUNCIL_NEED:` lines and ignore the comma list (needs may contain commas).
   If it is absent, this is an older council: parse the two pre-v1 lines,
   split `COUNCIL_NEEDS` on commas, and treat `COUNCIL_ACTION` and
   `COUNCIL_LOG` as `none`.
3. **Treat as low** — block and escalate — when any of these holds:
   - no trailer, or a `COUNCIL_VERDICT` line that does not match the format;
   - the verdict is `NONE`;
   - the verdict is not one of the IDs this brief sent;
   - the confidence is not exactly `high`, `medium` or `low`.

   A trailer that cannot be read is a council that did not decide. Failing
   closed is the whole point.

## Act

- **high** → proceed with the verdict's option. `COUNCIL_ACTION` is the
  one-line plan; the tier of what you then do is still classified normally.
- **medium** → first check every `COUNCIL_NEED` item that can be checked
  **locally and cheaply** — read the file, run the test, grep the repo. If a
  check contradicts the verdict, **block** (record the contradiction). If the
  checks pass or nothing is checkable, proceed with the option.
- **low** → **do not proceed.** Write a `BLOCKED_` file and escalate it in the
  return briefing. Never "proceed cautiously": a low verdict is the council
  reporting it lacks the information to decide, and acting anyway discards the
  one useful thing it produced.

Proceed on the verdict **as the Judge synthesized it**. Do not override the
Judge because you disagree — your context is the one the council exists to
bypass.

No verdict, at any confidence, unlocks the high tier. A high-confidence verdict
recommending a high-tier action is recorded inside the `BLOCKED_` file as a
recommendation.

## Record

Log intent first (the decision and the council run about to start), then the
result. The decision entry (template in `templates.md`) carries:

- the brief's option IDs and labels;
- panel, size (lite/full), rounds, whether research ran;
- verdict ID, confidence, `COUNCIL_ACTION`;
- `COUNCIL_LOG` path — read the seat summaries **from that log** rather than
  asking for non-quiet output; if it is `none`, say so;
- every `COUNCIL_NEED` line.

Every `COUNCIL_NEED` item goes to the return briefing's "Questions the council
couldn't answer" section, and to the handoff dump's open questions. Never drop
one silently — they are the things only the user can close.

## When the council is not installed

SKILL.md §8: best-effort single-model reasoning in writing, easily-reversible end
of medium only, logged `⚠ UNVERIFIED`.
