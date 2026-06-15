# `@qa-review` Annotation Grammar

`@qa-review` annotations are inline comments bug-finders place in source files. They are the per-file record of *what* was checked from *which target's* angle. Coverage tracking proper lives in `.qa/targets.md`; annotations explain *how* each file participates in each target.

This reference is the single source of truth for the annotation grammar. The explorer reads annotations to find gaps; the bug-finder writes them; the assessor updates them when an issue's status changes.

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

## How the assessor updates annotations

When an issue file's status changes (suspected → reproduced → confirmed/known/challenged/out-of-scope), the assessor extends the corresponding `@qa-review: issue` line with the verdict, e.g.:

```
// @qa-review: issue — bug-2026-05-06-stale-oracle.md | assessed 2026-05-06 | status: confirmed | severity: high | likelihood: possible
```

## The `@qa-review-stale:` variant

When the `qa-migrate-annotations` skill re-applies an annotation after a tree-changing git operation (`git checkout`, `git pull`, `git rebase`, `git merge`) and the surrounding context drifted enough that the body around the annotation's anchor no longer matches snapshot, the skill rewrites the prefix from `@qa-review:` to `@qa-review-stale:`. The four forms keep their semantics, but the stale flag signals that the previous pass's claim may no longer hold because the code underneath has changed.

The grammar of stale annotations is identical to the non-stale form, with `@qa-review-stale:` substituted:

```
// @qa-review-stale: reviewed — <target name> — <prior summary>
// @qa-review-stale: todo     — <target name> — <prior dimension>
// @qa-review-stale: risk     — <target name> — <prior concern>
// @qa-review-stale: issue    — <issue filename> — <prior pointer>
```

### How the explorer handles stale annotations

In addition to the rules in "How the explorer mines annotations" above:

- `@qa-review-stale: reviewed` → emit a **re-review target** naming the original target and adding "(prior pass migrated; verify the prior reviewed dimensions still hold against the current code)".
- `@qa-review-stale: todo` → treat exactly like a non-stale `todo` (emit a re-target), but note in the target description that this was migrated from a prior pass.
- `@qa-review-stale: risk` → emit a **re-evaluation target** (same as for a non-stale `risk`, per the existing rule "Every `risk` → one re-evaluation target").
- `@qa-review-stale: issue` → emit a **re-assessment target** that points the assessor at the linked issue file; the assessor's job is to verify the issue's claim still applies under the changed code.

### How the bug-finder handles stale annotations

When the bug-finder addresses a stale annotation for the **same target**, it **MUST** overwrite the stale annotation with a fresh non-stale one — the same rule as `todo` → `reviewed` today. This is how the system converges back to clean annotations: every stale flag is removed by the agent that re-verifies it.

### How the assessor handles stale `issue` annotations

When the assessor runs against an issue whose source `@qa-review-stale: issue` annotation exists, the assessor re-investigates and overwrites the annotation with a non-stale `@qa-review: issue` annotation (same line format as today, just dropping the `-stale` suffix). This is the assessor's already-documented "update the annotation as the issue's status evolves" rule, extended to the stale case.

### Why this variant exists

Annotations are textually anchored to source code. When code changes underneath them, the annotation may still be valid (small body edits don't invalidate a `reviewed` claim about input validation) or may not (a rewritten function shouldn't keep its old `reviewed` flag). `qa-migrate-annotations` is conservative: any non-trivial body drift around the annotation's anchor forces the prefix to `@qa-review-stale:` so the next QA pass will check rather than trust. The stale flag is only removed by an agent that has re-verified the claim against the current code.

### Citations inside stale annotations

`qa-migrate-annotations` does a best-effort remap of `L<n>` / `line <n>` / `Line <n>` citations inside the annotation body to reflect the snapshot→current line offset. Treat remapped citations as approximate hints — the line numbers may be off if code was inserted or removed inside the cited region. Always re-verify by reading the cited source line directly.
