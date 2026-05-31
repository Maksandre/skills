# `@qa-review` Annotation Grammar

`@qa-review` annotations are inline comments bug-finders place in source files. They are the per-file record of *what* was checked from *which target's* angle. Coverage tracking proper lives in `.qa/targets.md`; annotations explain *how* each file participates in each target.

This reference is the single source of truth for the annotation grammar. The explorer reads annotations to find gaps; the bug-finder writes them; the investigator updates them when an issue's status changes.

## The four annotation forms

Use the language's native comment syntax. Replace `//` with the appropriate comment marker (`#`, `--`, `;`, etc.).

```
// @qa-review: reviewed — <target name> — <concise, specific summary of what was checked>
// @qa-review: todo     — <target name> — <exactly what still needs checking and why it matters>
// @qa-review: risk     — <target name> — <a concrete risk you saw but did not turn into an issue>
// @qa-review: issue    — <issue filename> — <short pointer, updated later by investigator>
```

`<target name>` is the short name from `.qa/targets.md` of the target the bug-finder was reviewing. Without it an annotation is useless for coverage — a later reviewer cannot tell whether the pass is relevant to the target *they* are working on.

## Form-by-form semantics

- **`reviewed`** — bug-finder confirms a specific dimension was checked for a specific target. Naming the dimensions you checked is mandatory (e.g. *inputs validation, auth, state transitions, external calls, integer bounds, error paths, caller contracts, concurrency, invariants*). Omitting a dimension means you did not check it.
- **`todo`** — bug-finder explicitly leaves a dimension uncovered (out of scope for time, context, or complexity). The dimension **MUST** be named precisely, e.g. *"cross-contract invariants with VaultManager not verified"*, *"reentrancy path untested"*. Future explorers re-target these.
- **`risk`** — purely hypothetical concern (future code change, swapped dependency, unspecified deployment). If a concrete call chain exists in **current** code — even via a careless privileged actor (`treasury=0`, `receiver=0`, wrong callback target) — it is an `issue`, not a `risk`. Invalid hedges: out-of-scope, prior-audit-mentioned, upstream-does-it, owner/admin/governance-only, "documented as intentional", "not exploitable today".
- **`issue`** — points at the issue file produced for a suspected bug. The investigator updates this annotation as the issue's status evolves (suspected → reproduced → confirmed/known/challenged/out-of-scope).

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

## How the investigator updates annotations

When an issue file's status changes (suspected → reproduced → confirmed/known/challenged/out-of-scope), the investigator may extend the corresponding `@qa-review: issue` line with that status, e.g.:

```
// @qa-review: issue — bug-2026-05-06-stale-oracle.md | investigated 2026-05-06 | status: confirmed | severity: high
```
