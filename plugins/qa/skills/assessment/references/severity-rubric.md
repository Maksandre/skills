# Severity Rubric — Impact-First

Severity answers one question: **how bad is the harm that the proven, reachable, non-fabricated path actually causes?** It is impact-driven and **decoupled from poc-level** (proof-depth) and from likelihood (exploitability). You assign it only to findings that survived the validity decision tree as `confirmed`, `known`, or `out-of-scope`.

Produce two things: a **qualitative tier** and a **CVSS vector**.

## The four tiers

Normalize to a 4-level scale aligned with Immunefi v2.3 and CVSS v4.0 qualitative bands.

| Tier | CVSS band | General-purpose definition | Smart-contract anchor (Immunefi/Code4rena/Sherlock) |
|---|---|---|---|
| **Critical** | 9.0–10.0 | Direct, large-scale, irreversible loss of confidentiality, integrity, or availability across many users *or* the system itself. | Direct theft of user funds; permanent freezing of funds; protocol insolvency; manipulation of governance result. |
| **High** | 7.0–8.9 | Significant loss to a clearly identifiable subset of users or to a core function; no unusual privileges required. | "Assets can be stolen/lost/compromised directly (or indirectly via a valid attack path that does not have hand-wavy hypotheticals)." Direct loss of funds where an affected party loses >1% **and** >$10 of principal/yield. |
| **Medium** | 4.0–6.9 | Loss requires specific external conditions, or affects a non-core function; core availability/correctness impacted but funds not directly at risk. | "Assets not at direct risk, but a function of the protocol or its availability could be impacted, or value leaks via a hypothetical attack path with stated assumptions but external requirements." Loss >0.01% **and** >$10, or core functionality breaks. |
| **Low / QA** | 0.1–3.9 | Code-quality, defense-in-depth, or missing best-practice; no exploit path with material impact. | Non-critical: state-handling quirks, function incorrect vs. spec with no asset risk, off-chain monitoring gaps. Gas optimizations are out of scope here. |

When the qualitative tier and the computed CVSS band disagree, **the impact reasoning wins** — CVSS is a cross-check and a communication aid, not the arbiter. Explain the disagreement in `reasoning`.

**`critical` is yours to assign.** The upstream bug-finder files at most `high` (it is a reporter, not a judge), and the poc-writer only corrects an obviously-wrong hypothesis. You are the calibration authority: when the proven, reachable, non-fabricated impact meets the Critical bar (direct large-scale/irreversible loss, theft, permanent freeze, insolvency), promote `severity:` to `critical` and move the file to `.qa/issues/critical/` (see Output §1). A `critical` tier should be the product of this rubric applied to demonstrated impact — not inherited from the report.

## Developer-tooling and library impact tiers

Most non-blockchain assessment work concerns *developer tooling* — compilers, transpilers, linters, formatters, language servers, build tools, libraries embedded in other developers' code. The smart-contract impact anchors in the table above (theft, freeze, insolvency) **do not transfer** to this class of project, and naively reading "core functionality breaks → Medium" as "every silent integrity violation is High via `VI:H` in CVSS" is the single biggest source of severity inflation in this skill. Use the rungs below to anchor the tier *before* you fall back to the general definition.

### Trust-mode discipline (governs every other rung)

Most developer-tooling projects have two trust modes: a **default mode** where input is authored by the developer (trusted), and a **hardened/sandboxed mode** where input is untrusted (the project's documented untrusted-input API). Identify which mode the bug requires *before* assigning severity.

- Bug only manifests on **trusted developer input in default mode** → the "attacker" is the developer themselves, who can see the harm in their own git diff and re-run. **Cap at Low**, regardless of how silent or how irrecoverable the corruption appears in the PoC.
- Bug requires the **hardened/untrusted mode** AND grants a concrete capability *after* every other locked control fires → assess normally against the security tiers above.
- Bug requires hardened mode but the bypass grants no marginal capability (the next gate kills it; the function it would expose is also disabled; the data it would leak is non-sensitive) → **defense-in-depth, cap at Low**.

### Compiler / transpiler impact

- **Oracle-parity divergence on a rare pattern** (the project documents a reference implementation it targets, divergence is on a pattern unlikely in the documented corpus) → **Low / QA**. A maintainer's typical response is "minor edge case, accept" or `wontfix`.
- **Oracle-parity divergence on a common pattern** affecting visible output for typical inputs → **Medium**.
- **Compiler emits output that, in untrusted mode, opens a security property violation** (XSS via raw injection, SSRF via URL handling, RCE via deserialization) → Severity per the *security* impact (High/Critical), not per the parity dimension.
- **Compiler crash / hang on trusted input** (developer's own source) → **Low** (developer reruns / pins version). On *untrusted* input in hardened mode with no time bound → Medium; with a time bound that fires → Low.

### Linter / formatter impact

- **False positive with no auto-fix** (rule flags valid code, developer ignores or disables) → **Low / QA**.
- **Auto-fix mutates source on a rare valid pattern, visible in git diff** → **Low**. Even when the mutation breaks compilation of the file, git history is the recovery path; OS-project maintainers routinely close these as "low priority / contribution welcome." Only escalate to Medium if the pattern is common in real codebases (Bootstrap-, Tailwind-, framework-utility-grade ubiquity) AND the mutation is silent (exit 0, no diagnostic).
- **Auto-fix corrupts source on a common pattern, silent, exit 0** → **Medium**.
- **Linter crash on malformed input that bricks subsequent invocations** (poisoned cache, persistent state) → **Low** unless the trigger is reachable from untrusted input AND no manual recovery is documented.
- **Linter "deletes used code" because of a missing completeness signal in cross-file indexing** → **Low** by default (developer's own project, git recovery available); escalate to Medium only if the trigger is the documented default workflow and the precondition is "any project with a typo'd flag" — never above Medium without security-property violation.

### Library / SDK impact

- **API contract violation that breaks documented extension points** (e.g. a subclassing hook the docs name explicitly) → **Medium** if subclassers can detect the violation; **Low** if it only affects an obscure subclass pattern. Not High unless the violation is the gateway to a security-property bypass.
- **Documented option is silently ignored** in a path the docs name → **Medium**. Escalate to High only if the ignored option is a security-locked option in untrusted mode (and even then, see "Trust-mode discipline" above).
- **Documented invariant violated silently** (`compile(fix(s)) == compile(s)`, idempotency, byte-for-byte parity) → tier by who pays:
  - Trusted-input invariant on developer's own files → Low.
  - Untrusted-input invariant that admits a security property bypass → High.

### Pure-availability bugs (DoS class)

- **CLI / library DoS triggered by the developer's own input on their own machine** → **Low** (close laptop, fix file).
- **DoS in untrusted-input mode with no time bound and no per-call resource cap** → Medium → High by reach. Process-scoped (one worker dies, supervisor restarts) caps at Medium. System-wide persistent unavailability (poisoned shared cache, cross-tenant state corruption) → High.
- **Bypass of a DoS budget for a function that the *same* untrusted-input mode separately disables** → **Low / defense-in-depth**. The bypass grants no capability because the disabled function is the actual gate. Closing the budget hole without re-enabling the function is a code-quality fix.

### OS-maintainer calibration anchor

Before you commit to a tier of Medium or above, answer this one question in `reasoning`:

> *"If this report landed on the maintainers' issue tracker for an alpha-/beta-stage open-source project of this kind, would it be triaged as a security advisory (private disclosure → CVE), a regular bug (public issue, triaged into a milestone), a low-priority issue (label: 'help wanted' / 'good first issue'), or closed as wontfix / not-a-bug?"*

Honest answer mapping:
- "security advisory" → severity stays at the tier you assigned (Medium/High/Critical).
- "regular bug" → cap at **Medium**.
- "low-priority issue" → cap at **Low**.
- "wontfix / not-a-bug" → revisit Phase 4: this is likely `challenged`, not `confirmed`.

This anchor is calibration, not arithmetic. If your tier and your honest answer disagree, write down why the rubric is right and the maintainer instinct is wrong — or downgrade.

## CVSS vector

Compute a CVSS v4.0 base vector (support v3.1 when the ecosystem or the GitHub Advisory data for the component uses it; many imports still do). Record the version. Example v4.0 anonymous-remote-full-impact:

```
CVSS:4.0/AV:N/AC:L/AT:N/PR:N/UI:N/VC:H/VI:H/VA:H/SC:N/SI:N/SA:N
```

The vector forces you to be explicit about attack vector, privileges, and impact dimensions — which is exactly the discipline that catches an inflated tier. If you cannot justify a metric value from the proven path, you cannot claim the tier that depends on it.

## Downgrade modifiers

Apply these **after** the base tier (Phase 7). They reflect that an impact behind unusual prerequisites is worth less. Each is drawn from Immunefi v2.3 / Sherlock policy and may be overridden by the project's scope docs.

- **Elevated privileges or uncommon user interaction required** → downgrade one level or reject. (Immunefi v2.3 explicit.)
- **Requires an attacker-controlled leaked key or privileged address, with no additional bug to obtain that privilege** → reject (excluded actor).
- **Requires another protocol's failure the attacker does not cause** (e.g. a stablecoin depeg the attacker doesn't trigger) → reject.
- **Composes another protocol (e.g. a flash loan) to reach an impact infeasible in isolation** → downgrade one level. The protocol is sound on its own; the amplification is the external part.
- **Depends on front-running on a chain with a private mempool** → downgrade: High→Medium, Medium→Invalid. (Sherlock.)
- **Single-occurrence DoS under a week with no time-sensitive function affected** → not Medium. (Sherlock.)

Do not stack modifiers blindly — if two describe the same underlying prerequisite, apply one. Name every modifier you apply in `reasoning`.

## Privileged-actor rule

If the exploit requires a privileged account (owner, admin, multisig, keeper, governance) to act maliciously, it is trusted-actor misbehavior, not an attack — **cap at Low** (often reject as an excluded actor; see the decision tree). The one exception: a **lower**-privileged role that can unilaterally affect a **higher**-privileged role (privilege escalation) — assess that normally, because obtaining the privilege *is* the bug.

## What severity is NOT

- **Not poc-level.** A bug proven only at L1 can still be `critical` *if* Phase 4 established a real reachable path; conversely an L2-proven bug can be `low` if the harm is trivial. The coupling is through provability (Phase 4), not through a level→tier table.
- **Not likelihood.** "Catastrophic but almost impossible" keeps the catastrophic severity and gets `likelihood: almost-impossible`. Do not average them.
- **Not scope.** `out-of-scope` findings keep their real severity.
