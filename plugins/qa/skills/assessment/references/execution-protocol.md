# Execution Protocol — Run the PoC, Judge the Trace

The single rule that separates this assessment from a desk review: **you execute the PoC and base your verdict on what actually happens, not on what the report says happens.** A narrative is a hypothesis; the trace is the evidence.

## 1. Execute, don't just read

Re-run every test in the issue's `poc:` field yourself, with maximum verbosity, and capture the full trace — the call sequence, state/storage diffs, events/logs, and the final assertion outcome. Use the run command from the test-layer mapping (`{{L1_LAYER}}` / `{{L2_LAYER}}`) for the level the test claims. Examples of "maximum verbosity" by ecosystem:

- Foundry: `forge test --match-test <PoC> -vvvv` (full call trace + storage diffs).
- Hardhat / JS: run with the project's trace/log flags; capture revert reasons.
- Generic (pytest, go test, cargo test, jest, …): run the single test verbosely and capture stdout/stderr + any state the test touches.

If L2 uses a live runtime, drive the test through the orchestrator-provided endpoint and read results back through the **same external interface** — do not peek at internal storage to confirm an external-facing claim.

## 2. Action-state differential verification

This is the core technique. A test that asserts "the attacker's balance went up" can be true while the protocol is perfectly fine (they deposited). What proves a bug is a **differential on a protocol invariant**:

1. **Snapshot** the relevant public state and view-function returns **before** the trigger — the specific variables, balances, totals, supply, access flags, or accounting values the claimed impact would move.
2. Fire the trigger exactly as the PoC does.
3. **Snapshot again** and compute the delta.
4. Assert the **direction and magnitude** of the delta match the claimed impact — and that a real **invariant is broken** (e.g. `sum(balances) != totalSupply`, collateral released without debt cleared, an access gate flipped), not merely that the attacker ended up where they wanted.

The technique generalizes beyond any one stack: HTTP response/DB-row diffs for web bugs, DB-row diffs for injection, filesystem diffs for path traversal, returned-value diffs for logic errors. If the PoC does not let you compute this differential, the proof is incomplete — say so, and lean on the source-level reachability proof from Phase 1 rather than on the green checkmark.

## 2.5 Blast-radius measurement (how common is the trigger?)

Action-state differential proves the bug fires on the crafted trigger. It does **not** prove how often the trigger appears in real codebases. A bug that fires only on `:not(.a>.b)` is narrower than a bug that fires on every stylesheet, and severity calibration depends on the distinction. After Section 2, sample the trigger rate:

1. **Pick a representative input corpus.** In order of preference: the project's own conformance suite or fixtures directory (e.g. `tests/fixtures/`, `conformance/`, `examples/`); the project's existing test inputs for the affected feature; one or two real-world projects the docs name (Bootstrap, framework templates, the project's own dogfooded examples); a small randomly-sampled crawl of public repos using the project, when the above are unavailable.
2. **Re-run the trigger against each input** — either by calling the buggy entry point directly, or by extending the PoC to iterate. Record the fraction of inputs that trigger the bug, and identify the *minimum syntactic shape* a triggering input must contain (e.g. "any rule with `:not(...)` whose argument contains an unbraced combinator").
3. **Map the trigger shape to a population estimate.** "Common in Bootstrap-utility-grade idioms" vs. "appears once in an obscure IE-filter compatibility pattern" vs. "requires the developer to type a specific 22-byte string." Be honest — extrapolating from a 1-of-1 crafted input to "all users affected" is the single biggest extrapolation tell.
4. **Record the result.** In the Investigation section's PoC execution evidence block: "Trigger fired on N/M corpus inputs (X%); minimum trigger shape: `<shape>`; population estimate: `<rare | uncommon | common | universal>`."

If the project has no corpus and you cannot find any real-world examples that contain the minimum trigger shape, mark the population estimate as `rare` and feed that into severity (per the developer-tooling tier rules in `severity-rubric.md`) and likelihood (per `likelihood-rubric.md`).

## 3. The "would flip on fix" check

A genuine PoC, by construction, depends on the bug. If you can derive the corrected behavior (from the spec, the surrounding code, or an obvious clamp/guard that is missing), reason about whether the test would **flip from pass to fail once the bug is fixed**. A PoC that would still pass against a corrected implementation is testing something other than the bug — treat that as a fabrication tell (checklist item 19/20). In this pipeline there is usually no patched branch to run against, so this is a *reasoning* step, not necessarily an execution step; the practical substitute for "run against the patched version" is confirming the assertion is pinned to the **buggy** value and would break under the fix.

## 4. Diff every cheatcode / test-double against the fabrication checklist

For each test-environment manipulation in the PoC — every mock, impersonation, seeded balance, stubbed dependency, time/block warp, skipped step — write down the one-line answer to *"which production mechanism does this correspond to?"* If the answer is "none," you have found a fabrication; route it through `poc-fabrication-checklist.md` and cite the item. This step and Phase 3 are the same audit viewed from the execution side: the trace tells you exactly which manipulations the test actually relied on to go green.

## 5. Prefer the project's own harness

If the PoC introduces a bespoke `setUp()` / fixture that diverges from how the project's existing tests of the same feature are wired, that divergence is a yellow flag worth a second look — bespoke setup is where unrealistic preconditions hide. The most trustworthy PoC follows the same structure, patterns, and utilities the original project tests use. You are not required to rewrite it, but if the green result hinges on the custom setup, scrutinize that setup against Section B and C of the fabrication checklist.

## 6. Isolation when re-running

Sibling assessors share the live runtime. Any identifier your re-run creates — account, key, namespace, tenant, asset, collection — **MUST** be derived from the nanosecond clock or this issue's filename. A hardcoded `alice`/`subnet-1` collides with a sibling and produces a flake you might misread as a result. Never touch the infrastructure scripts; if the runtime is unhealthy, create a human ticket and stop.

## What to record

In the Investigation section's "PoC execution evidence" block, give: the exact command(s) you ran, the pass/fail outcome, the before/after state values and the computed delta, the invariant you checked, the **trigger rate on the representative corpus and the minimum trigger shape** (from §2.5), and a one-line verdict — *reproduced and invariant broken* / *runs green but invariant intact (no real bug)* / *did not run*. Paste the decisive lines of the trace, not the whole thing.
