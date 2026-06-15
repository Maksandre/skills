# Investigation Section — Output Template

Append this block to the issue markdown body, verbatim structure, filled in. It is the human-readable record behind the YAML verdict. Keep each part terse; paste only the decisive evidence, not whole traces.

```markdown
## Investigation

### Verdict
<known | confirmed | challenged | out-of-scope>
Decision-tree node: <the numbered node from validity-decision-tree.md where you stopped, e.g. "node 5 — PoC fabricated", "node 7 — end-to-end path closes with defense-in-depth → severity: low">

### Severity (impact-first)
- Tier: <critical | high | medium | low>
- CVSS: <vector string> (<v4.0 | v3.1>)
- Basis: <the proven harm — what is lost, for whom, how much; why this tier and not one higher/lower>
- Maintainer-triage anchor: <"security advisory" | "regular bug" | "low-priority issue" | "wontfix" — how an OS maintainer of this kind of project would label the report; required for tier ≥ Medium per severity-rubric.md "OS-maintainer calibration anchor">

### Likelihood (independent)
- Level: <almost-certain | likely | possible | unlikely | almost-impossible>
- Named factors: <attack vector; access-ladder position of the minimum viable attacker; preconditions; capital vs. extractable value; race/timing window; reversibility; public-exploit/EPSS signal if any>

### Trust-mode Decomposition (Phase 1.5)
- API surface invoked: <`compile()` / `hardened().compile()` / CLI `<sub>` / parser stage / linter rule / N/A>
- Input controller in realistic deployments: <developer authoring source / embedder accepting user submissions / CI bot / …>
- Trust mode required: <default-trusted | hardened-untrusted | both | N/A — single trust boundary>
- Forward gate walk (hardened-mode only): <each later locked control + whether it kills the capability; or "developer is the attacker, capped at Low" for default-mode-only>

### Reachability
<Trace from public entry point to the buggy line, pass/fail at each check. Where does the path die, or how does it reach the bug from an in-scope actor? Include the forward trace past the buggy line through every later gate (node 7 of the decision tree).>

### PoC Execution Evidence
- Command(s) run: <exact commands>
- Outcome: <green/red, per test file>
- Action-state differential: <before → after for the invariant variables; computed delta; the invariant checked>
- Blast-radius measurement: <trigger fired on N/M corpus inputs (X%); minimum trigger shape: `<shape>`; population estimate: `<rare | uncommon | common | universal>`; corpus source: `<path>`>
- Verdict: <reproduced and invariant broken | runs green but invariant intact | did not run>
<decisive trace lines>

### Fabrication Audit
<Per triggered checklist item: "#N — <PoC line> — corresponds to no production mechanism because …". Then: "No other fabrications found." For justified manipulations, name the real mechanism each stands in for.>

### Threat-model Audit (Phase 3.5)
- Named attacker: <a role, not an adjective>
- Concrete gain: <asset / dollar / data sensitivity / "developer wastes N minutes">
- Concrete cost: <capital / time / prerequisite access / infrastructure>
- Vulnerable-deployment population: <all hardened embedders / all CLI users / fraction with quirk X / "the reporter only">
- Extrapolation tells triggered: <any of the domain overlay's tells; "none" if clean>

### Downgrade Modifiers Applied
<each modifier applied with its reason, or "none">

### poc-level Validation
- Claimed by poc-writer: <1-2>
- L2 environment used: <primary {{L2_LAYER}} / fallback {{L2_FALLBACK_LAYER}} — if fallback, the poc-writer's stated reason the primary was impossible, and whether it holds>
- Validated: <1-2> (reason if changed, e.g. "downgraded 2→1: L2 test calls Module::run() in-process; {{L2_LAYER}} names <external driver> which the test does not use" / "kept at 2 but fallback unjustified → likelihood lowered")

### Known-Issue Search
<sources searched (CVE/NVD, GitHub Advisory, prior audits, project changelog/issues, docs known-issues), and results/links — or why external sources were N/A>

### Scope Analysis
<in `{{SCOPE}}`? buggy code and/or effect reach the review surface? — the basis for in-scope vs out-of-scope>

### Reasoning
<Why this verdict and not another. Why this severity and this likelihood and not higher/lower. The one safeguard that was supposed to prevent this — is it truly broken? If the bug is real but capped at Low by trust-mode-decomposition or end-to-end-path-closes, say which and why.>
```
