# Validity Decision Tree

Walk this **in order**. The **first matching node wins** — stop there and record which node you stopped on in the Investigation section. This is what makes the verdict auditable: a human can replay your reasoning node by node.

The tree decides `status`. Severity and likelihood (Phases 5–6) are assigned afterward, only for findings that exit as `confirmed`, `known`, or `out-of-scope`. Nodes 7 (end-to-end exploit path) and 8 (above impact threshold) may pin `severity: low` even when status is `confirmed` — that is the point of these gates, not a bug.

## Triage quality bar (Phase 0 gate, checked first)

Before the tree, the report must be assessable at all. A report passes the bar only if it has:

- a **named affected component** — file + line, address, or URL + parameter;
- a **reproduction** — explicit, minimal steps or a runnable PoC;
- **quantified or quantifiable impact** — what breaks, for whom, how much;
- the reporter's **assumptions** stated, so you can try to falsify them.

If the PoC is absent and the issue cannot be clearly understood without one, or a required element above is missing, do not invent it. Set `status: challenged`, `reasoning: needs-more-info: <what is missing>`, and stop. An un-assessable report is not a confirmed bug.

## The tree

1. **In scope?** Is the affected component within `{{SCOPE}}` (the user-specified review surface) — its file paths, addresses, deployed chains? If neither the buggy code **nor** its observable effect reaches `{{SCOPE}}` → **`out-of-scope`**. (Still assign real severity in Phase 5; out-of-scope is relevance, not impact. If any in-scope path reaches the bug, continue — it is in scope.)

2. **Already known?** Does it match a prior audit finding, a CVE/NVD entry, a GitHub Advisory, a public Immunefi/Code4rena/Sherlock report, the project's changelog/`SECURITY.md`/closed advisories, or a "known issues" list in the `docs:` references? Run the known-issue search below before answering. If yes → **`known`** (set `reasoning` with the link/evidence; still assign severity).

3. **Requires an excluded actor?** Does the attack require a trusted admin/owner/keeper/governance acting maliciously, a leaked key, sequencer downtime, a chain re-org, or another protocol's failure the attacker does not cause? If yes → **`challenged`** (invalid), **unless** the project's scope docs explicitly make that actor untrusted. Your domain overlay lists the defaults; project scope overrides them.

4. **PoC executable?** Did the PoC compile, run, and produce a non-trivial state change or assertion (per `execution-protocol.md`)? If it does not run or produces nothing → **`challenged`** (`could-not-reproduce`), unless Phase 1 independently proved the defect from source and the test is merely weak — then note it and continue on the source-level proof.

5. **PoC fabricated?** Apply the 22-item checklist (`poc-fabrication-checklist.md`) + the domain overlay's fabrication tells. Any unjustified fabrication that bypasses a control in the security argument → **`challenged`** (cite the specific item + PoC line).

6. **Reachable?** Is there a real call path from an in-scope actor's permitted entry points to the vulnerable line, given the actual access controls (Phase 1 reachability trace)? If no path exists → **`challenged`** (not reachable).

7. **End-to-end exploit path closes?** This is the forward-trace twin of node 6: walking *past* the buggy line, does the attacker's capability survive every subsequent gate to produce a damaging artifact? Read Phase 1.5's trust-mode decomposition output and Phase 1's forward-trace. A green PoC proves the *trigger* fires; this node asks whether the trigger translates into damage.

   - If a later gate kills the capability (another locked option in the same mode rejects, the function the bypass would re-enable is *separately* disabled, the leaked data is non-sensitive, the downstream consumer sanitizes the value the bypass produced) → **`confirmed`** with `severity: low` (defense-in-depth: the bug is real but does not grant a marginal capability). Do not mark `challenged` — the defect is still worth fixing.
   - If the only "attacker" the path admits is the developer themselves on their own input in a project that documents distinct trusted/untrusted modes → **`confirmed`** with `severity: low` (trust-mode-bounded; the developer is the excluded actor for impact ≥ Medium). The bug is still real and worth filing, just QA-grade.
   - If the report's own conditions contradict themselves (it requires both A and not-A, or proposes weakening a budget for a function the same configuration disables) → **`challenged`** with `reasoning: internal-contradiction: <quote>`.
   - Otherwise → continue to node 8.

8. **Above the impact threshold?** Does the loss/breakage clear the Medium bar (smart-contract anchor: an affected party loses >0.01% **and** >$10, or core functionality genuinely breaks; general anchor: a real security property is violated, not just a code-quality nit)? Read your domain overlay's "Impact-threshold guidance" and `severity-rubric.md` §"Developer-tooling and library impact tiers" before answering — for developer tooling, "core functionality breaks" does not automatically clear the Medium bar (a linter mutating source on a rare pattern is Low). If it is real but below the bar → **`confirmed`** with `severity: low` (it is still a real finding, just QA-grade).

9. **Survives all of the above** → **`confirmed`**. Set `reasoning` with the reachability chain and the proven-impact summary, then assign severity (Phase 5) and likelihood (Phase 6).

## Known-issue search (mandatory before node 2)

Search, and record what you searched and what you found:

**General software**
- CVE / NVD by component name and version.
- The GitHub Advisory Database (CVSS + EPSS + CWE + first-patched-version) across its supported ecosystems: Composer, Erlang, GitHub Actions, Go, Maven, npm, NuGet, pip, Pub, RubyGems, Rust, Swift.
- The project's `SECURITY.md`, changelog, release notes, and closed security advisories.
- The reported version vs. the latest released version (already fixed upstream?).

**Smart contracts**
- The README's "previous audits" section. Issues from prior contests marked `won't fix`, or prior audits marked `acknowledged (not fixed)`, count as known.
- Code4rena public reports, Sherlock contest reports, Immunefi competition findings / top-bug archives.
- Deployed bytecode hash vs. the audited commit on the block explorer; proxy/implementation upgrade history since the audit.
- The project's own GitHub for PRs/commits touching the affected function — a fix may already be on `main` but not yet deployed.

If the project is small/private with no web presence, search the local repo (git history, issues, docs) and note that external sources were not applicable — do not skip silently.

## Status definitions (what you write)

- **`confirmed`** — real, reachable, non-fabricated, impactful, **not** already known. The only status that should reach a human as "new actionable finding."
- **`known`** — real but already documented / audit-reported / fixed-upstream / acknowledged design trade-off.
- **`challenged`** — not real, not reachable, PoC fabricated or non-running, below threshold-as-claimed, or needs-more-info. Always set `reasoning` with the specific refutation.
- **`out-of-scope`** — real bug whose buggy code **and** observable effect both lie outside `{{SCOPE}}`. Severity unchanged by this status.
