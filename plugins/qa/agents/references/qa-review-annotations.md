# `@qa-review` Annotation Grammar

`@qa-review` annotations are inline comments bug-finders place in source files. They are the per-file record of *what* was checked from *which target's* angle. Coverage tracking proper lives in `.qa/targets.md`; annotations explain *how* each file participates in each target.

This reference is the single source of truth for the annotation grammar. The explorer reads annotations to find gaps; the bug-finder writes them; the assessor updates them when an issue's status changes.

There are **two levels** of annotation, written by two different agents:

- **File-level `@qa-review-file:`** — one per source file, at the top of the file. Written **only by the explorer**. It records that the whole file has been *accounted for*: either it feeds a functional target, or it carries no logic worth reviewing. See "The file-level annotation" below.
- **Function/block-level `@qa-review:`** — the four forms (`reviewed`/`todo`/`risk`/`issue`) below. Written **only by the bug-finder**, placed above the specific function/method/block they describe.

The two never substitute for each other: a file's `@qa-review-file:` line is the explorer's terminal *"this whole file is accounted for"* certificate; the bug-finder's `@qa-review: reviewed` lines say *which dimensions of a specific target were actually checked*.

## The four annotation forms

Use the language's native comment syntax. Replace `//` with the appropriate comment marker (`#`, `--`, `;`, etc.).

```
// @qa-review: reviewed — <target name> — <concise, specific summary of what was checked>
// @qa-review: todo     — <target name> — <exactly what still needs checking and why it matters>
// @qa-review: risk     — <target name> — <a concrete risk you saw but did not turn into an issue>
// @qa-review: issue    — <issue filename> — <short pointer, updated later by assessor>
```

`<target name>` is the short name from `.qa/targets.md` of the target the bug-finder was reviewing. Without it an annotation is useless for coverage — a later reviewer cannot tell whether the pass is relevant to the target *they* are working on.

## Form-by-form semantics

- **`reviewed`** — bug-finder confirms a specific dimension was checked for a specific target. Naming the dimensions you checked is mandatory (e.g. *inputs validation, auth, state transitions, external calls, integer bounds, error paths, caller contracts, concurrency, invariants*). Omitting a dimension means you did not check it.
- **`todo`** — bug-finder explicitly leaves a dimension uncovered (out of scope for time, context, or complexity). The dimension **MUST** be named precisely, e.g. *"cross-contract invariants with VaultManager not verified"*, *"reentrancy path untested"*. Future explorers re-target these.
- **`risk`** — purely hypothetical concern (future code change, swapped dependency, unspecified deployment). If a concrete call chain exists in **current** code — even via a careless privileged actor (`treasury=0`, `receiver=0`, wrong callback target) — it is an `issue`, not a `risk`. Invalid hedges: out-of-scope, prior-audit-mentioned, upstream-does-it, owner/admin/governance-only, "documented as intentional", "not exploitable today".
- **`issue`** — points at the issue file produced for a suspected bug. The assessor updates this annotation as the issue's status evolves (suspected → reproduced → confirmed/known/challenged/out-of-scope).

## Critical-hypothesis discharge tags (the asymmetry brake)

A filed bug is verified four more times (poc-writer, skeptic, advocate, assessor); a `reviewed` "safe" verdict is verified by **no one**. To stop a single wrong "safe" from permanently closing a money/auth question, money-movement and authorization hypotheses carry a recheck handshake across three agents:

- **Explorer** appends `[critical-hypothesis]` to a target line for a value-movement or authorization hypothesis (see `explorer.md` step 7).
- **Bug-finder**, if it discharges that hypothesis `reviewed` instead of filing an issue, writes a **refutation-style** annotation tagged `[crit-hypothesis: discharged]` — quoting the guard, naming the branch it sits inside, and showing the bypass fails on every branch (incl. the absent/default/unauthenticated-field branch and already-advanced stored states). Example:
  ```
  // @qa-review: reviewed — request field malleability — [crit-hypothesis: discharged] the quantity field is outside the signed token, but the per-step bound at L<NN> runs in BOTH branches: when present it is checked against the remaining allowance, and when absent the request is rejected earlier at L<MM> (field-required guard); no absent-field-on-already-advanced path reaches the effect.
  ```
- **Orchestrator** (find-bugs Step-2 discharge-recheck gate) greps the `@qa-review: reviewed` lines for `[crit-hypothesis: discharged]` and spawns a second, independent bug-finder to refute it. That re-checker resolves it to one of **three terminal tags, always rewriting `discharged` off the reviewed line**:
  - `[crit-hypothesis: re-verified]` — the discharge held on every sub-claim. No issue filed.
  - `[crit-hypothesis: refuted]` — the discharge was wrong; the re-checker found the bypass and **files an issue**.
  - `[crit-hypothesis: partially-refuted]` — the discharge was a **mixed verdict**: some sub-claims held but at least one was overturned. The re-checker files an issue for the overturned part and appends its id (e.g. `[crit-hypothesis: partially-refuted] → bug-<id>`). Use this whenever the recheck neither fully holds nor fully collapses — it is the terminal tag for the common "narrow facts re-verified, broad claim refuted" outcome, so the re-checker is never forced to leave `discharged` in place just because the result wasn't binary.

  All three are terminal — never rechecked again. The gate's exit condition is that **no reviewed line still says `discharged`**, so the re-checker must never leave the tag behind (a filed issue with the tag left in place would loop the gate forever). The explorer must not re-target any of these tags (see "How the explorer mines annotations").

## The file-level annotation: `@qa-review-file:` (explorer-owned)

The four forms above are **function/block-level** and are the bug-finder's. There is exactly **one** file/module-level annotation, written **only by the explorer**. It has no sub-keyword — just the prefix and a free-text comment:

```
// @qa-review-file: <comment — why this file needs no review, or the risks/attacks that were checked>
```

It is a **terminal** marker: it certifies the explorer is *done with this file* — nothing left to target on it. The comment is one of two things:

- **For a file that carries no reviewable logic** (barrel, types-only, thin facade, generated, test, test-support, trivial delegation): a brief reason *why no review is needed*, e.g. `barrel: re-exports target-registry-query helpers only, no logic` or `test-support: imported only by *.test.ts`.
- **For a file that was reviewed**: a short list of the risks/attack classes that were actually checked (synthesised from the bug-finders' function-level `@qa-review:` lines already in the file), e.g. `checked: secret-ref resolution, active-gating skip, account-override parity — no unresolved-ref leak`.

Its purpose is to make "this file was never looked at" impossible: at the end of a run every source file in scope carries one `@qa-review-file:` line, and `skills/find-bugs/scripts/validate-annotations.sh` reports — and fails on — every file that does not.

### Placement

A single `@qa-review-file:` line at the **top of the file** — the first comment block, before code. One per file. Use the language's native comment syntax.

### Timing — this is a *post-hoc* certificate, never a pre-emptive label

`@qa-review-file:` is stamped **only once the work behind it is actually done**:

- **Stamp it only when the explorer concludes nothing more is left for this file** — i.e. the file has no reviewable logic, OR every target the file participates in has already been reviewed by bug-finders (their function-level `@qa-review:` lines are present and any `todo`s on them are resolved). In the find-bugs loop this is the *terminal* explorer pass — the one that returns `No new targets`.
- **Never stamp it pre-emptively.** Inventing a target for a file and immediately marking that file `@qa-review-file:` in the same pass is an **ERROR** — the bug-finder has not reviewed the target yet, so the certificate would be a lie. A file you just created a target for stays **unannotated** until a later pass confirms its targets are done.

### Rules for `@qa-review-file:`

- **Only the explorer writes it.** Bug-finders write the four function-level forms and **MUST NOT** add, move, edit, or delete a `@qa-review-file:` line. A bug-finder that reaches a file with no `@qa-review-file:` line treats it as an explorer-not-yet-done signal, not something it fixes.
- **"No review needed" must be defensible.** A file with real branching, state mutation, validation, credential/secret handling, arithmetic, or any exported function that *does work* does **not** get a "why no review needed" comment — it must actually be reviewed (targeted → bug-finder → then stamped with the risks/attacks checked). Mislabelling a live file as needing no review silently buries it — exactly the failure this annotation exists to prevent.
- **A value-handling file is never waved through on cosmetic-diff grounds.** If the file moves or accounts value (transfers, mints/burns, fees, rewards, dividends, balances, allocations, supply totals, tracked-resource lifecycle), the *size or triviality of its change* (log-level tweak, rename, formatting, comment-only) is **not** a reason to stamp it "no review needed / no behavioral effect." Such a file must be targeted and reviewed for its value behavior before it can be stamped — the cosmetic look of a diff says nothing about the safety of the value path underneath it.
- **Exactly one line per source file in scope, by run's end.** `validate-annotations.sh <scope>` lists every file still missing it; the explorer's terminal pass is not finished until that list is empty.

### How the explorer mines `@qa-review-file:` on later runs

- A file already carrying a `@qa-review-file:` line is *done* — do not re-stamp it, unless the code under it changed materially since (then re-verify and rewrite the comment).

## Rules bug-finders MUST follow

- **Be specific.** Describe concisely but clearly what was reviewed.
- **Be terse.** One line, no flourish. If it does not fit, split into multiple annotations, each naming a distinct aspect.
- **Always name the target.** Without the target name, the annotation is useless for coverage.
- **Name the dimensions you checked.** Omitting a dimension means you did not check it.
- **If any dimension of the target is out of scope, leave a `todo` naming exactly what remains.** Examples: `@qa-review: todo — withdraw collateral — cross-contract invariants with VaultManager not verified`.
- **When you address an existing `todo` whose target matches yours, delete the todo and replace it with a `reviewed` stating what you just did.** Do not leave a stale `todo` next to a `reviewed` — future agents get conflicting signals. Do **not** touch todos that belong to a different target.
- **When you re-evaluate an existing `risk` (per an explorer re-evaluation target), you MUST delete the `risk` line and replace it with either `issue` (filed) or `reviewed` (with citation showing it is purely hypothetical).** Leaving the `risk` line in place re-triggers the explorer next loop and the run never terminates.
- **Do not duplicate a `reviewed` already present for the same target and dimension.** If your pass went deeper, you **MAY** add a second `reviewed` line naming the extra dimension.

## Placement

- Place annotations directly above the function, method, or file-level item they describe — not at the top of unrelated blocks.
- One function **MAY** carry multiple `@qa-review` lines (different targets, different dimensions, a `todo` + a `risk`, etc.).
- Annotate every file that participates in the target's flow — not just the one where a bug was found. Silent files look unreviewed to future agents.

## How the explorer mines annotations

The explorer greps the codebase within scope for `@qa-review:` and uses the annotations to find gaps:

- A `todo` whose target is checked-off → refined re-target on the missing dimension.
- **Every `risk` → one re-evaluation target**, citing its `<file>:<line>`. Suppress only on exact `<file>:<line>` match. Scenario-name match does **not** suppress.
- A file with zero annotations that touches an entry point, privilege check, or state-mutation hotspot is treated as never-reviewed — formulate a target that forces its review.
- A target marked checked in `.qa/targets.md` whose supporting code carries no `reviewed` annotations for that target is a suspicious coverage claim — emit a re-review target.
- A `reviewed` tagged `[crit-hypothesis: discharged]` is **not** an explorer re-target — the orchestrator's discharge-recheck gate owns it. The terminal tags `[crit-hypothesis: re-verified]` (held), `[crit-hypothesis: refuted]` (overturned, issue filed), and `[crit-hypothesis: partially-refuted]` (mixed verdict, issue filed for the overturned part) mean the recheck already ran. Leave `discharged` and all three terminal tags alone.

## How the assessor updates annotations

When an issue file's status changes (suspected → reproduced → confirmed/known/challenged/out-of-scope), the assessor extends the corresponding `@qa-review: issue` line with the verdict, e.g.:

```
// @qa-review: issue — bug-2026-05-06-stale-oracle.md | assessed 2026-05-06 | status: confirmed | severity: high | likelihood: possible
```
