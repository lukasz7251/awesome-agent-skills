# Debate protocol

## The veto standard (anchor everything here)

A **VETO** is reserved for exactly two things:
1. The proposal **fails to deliver a working MVP/PoC** of the task (a fatal logical flaw — e.g.
   guaranteed deadlock, a mechanism that cannot work, a missing piece that makes the feature non-functional).
2. The proposal **breaches a hard rule** — security, the authority **ceiling** (merge / infra / cloud),
   or the task's acceptance criteria.

Everything else — style, naming, "I'd prefer X", perfectible-later — is a **non-blocking note**, never a
veto. State this standard in every member's prompt; it is what makes unanimity reachable.

## Bounded round loop (N=6 per proposal × K=3 proposals)

Per **proposal**:
1. Driver presents the **proposal** + full context (task, spec, constraints, **prior-round protocol**).
2. Each member **and the driver** reply with a machine-parseable first line:
   `VOTE: APPROVE` or `VOTE: VETO`, then (if veto) `BLOCKING OBJECTION:` + `WHAT WOULD CHANGE MY VOTE:`,
   then optional `NON-BLOCKING NOTES:`. Driver tallies **from the `VOTE:` line only** — never semantic guess.
3. **All APPROVE ⇒ CONSENSUS** (write the minutes, then grant authority).
4. **Any VETO ⇒** circulate the objection to all members → refine the proposal / argue to **convince the
   vetoer** → re-vote. Repeat **up to N=6 rounds** on this proposal.
5. **Cap hit (no unanimity at N) or a veto declared irreconcilable ⇒ REJECT this proposal.** Driver
   synthesizes a **genuinely different** approach → new proposal (back to step 1).

After **K=3 distinct proposals** are all rejected ⇒ **escalate to the human** with the full protocol.
(Total ≤ N×K = 18 rounds — bounded, guaranteed to terminate. This replaces the unsound "unlimited rounds".)

## Convincing the vetoer

The goal is **unanimity, not out-voting**. When a veto lands, the other members + driver must either
**refine the proposal** to remove the blocking objection, or **persuade** the vetoer with evidence
(web-grounded where relevant). A veto that the proposal genuinely cannot satisfy is a signal to **change
the approach** (new proposal), not to override the vetoer.

## Mandatory minutes (the written protocol)

Write a minutes file (e.g. `council-notes/<date>-council-<topic>.md`) **before granting any authority**,
and embed it in the authorizing PR body. Required structure:

```markdown
# Grand Council — minutes
Subject · Date · Decision standard (MVP/PoC) · Outcome (UNANIMOUS / escalated, after R rounds)

## Roster & config
| member | family | invocation | reasoning | web |

## Round <n>
| member | VOTE | statement / argument | (veto) objection + what-would-change | sources |
... one block per round ...

## Refinement (after each veto)
- [member] objection → change made (or why rejected)

## Authority granted (or escalation)
- what consensus authorizes · what it does NOT (ceiling) · any logged deviation from the human's ask
```

The minutes must make *who blocked what, why, and how it resolved* auditable by a human after the fact —
especially since this consensus can authorize push/PR without a per-decision human touch.

## Common failure modes (designed against)

| Failure | Guard |
|---|---|
| Infinite trivial-tweak loop | hard N=6 round cap → reject → new proposal → K=3 → human |
| Perfectionism deadlock | MVP-anchored veto standard; preferences are non-blocking |
| Vendor double-veto | one-per-family roster (`roster.md`) |
| Brittle vote parsing | deterministic `VOTE:` line, not semantic guessing |
| Cost blow-up | reserved for hard decisions only; bounded rounds |
| Authority overreach | ceiling (merge/infra/cloud) enforced regardless of consensus; push needs standing arming |

## Gate variant (automated-action sign-off — higher bar)

When the council is convened to sign off an **automated action that lands code** (the human pre-authorized,
council-gated — e.g. an auto-merge), the standard **shifts UP** from the design MVP-bar — because code is
about to land on the mainline:

- **Demand hard evidence.** The driver MUST present concrete proof the change **works** and **won't break
  the mainline**: green PR-CI, the local quality-cascade results (build + unit + any e2e/integration pass
  counts), and the **diff scope** (`git diff --name-only <base>...HEAD`). Missing/weak evidence ⇒ the
  member **VETOes and demands it** — never approves on "looks fine".
- **Certainty, not mere agreement.** A member votes APPROVE only when **certain** the action is safe.
  **Doubt is a veto.** The APPROVE line means literally *"I am certain this is safe to land as-is."*
- **Imperfection is acceptable ONLY IF BOTH hold:**
  1. **Blast radius contained** — the diff touches only the **intended scope**; no unrelated surface,
     shared contracts, or other platforms are modified unexpectedly.
  2. **Gaps are minor + justified** — e.g. a **mock** standing in for a real implementation blocked by an
     **external** dependency, a documented deferral, or a cosmetic rough edge. **Never** a failing test,
     an unmet **core** acceptance criterion, a red build, or anything that could destabilize the mainline.
- Every accepted imperfection is **enumerated + justified in the minutes**. Anything short of unanimous
  certainty ⇒ **do not act; leave the PR for the human.**

The council still never *grants* the action — it **certifies safety**; the human's standing authorization
does the rest (ceiling unchanged: no infra/cloud writes, unrelated surfaces read-only).
