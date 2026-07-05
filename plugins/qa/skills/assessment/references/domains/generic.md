# Domain Overlay — Generic (web / backend / CLI / library)

The general-purpose core (severity / likelihood / fabrication / decision-tree / execution) already applies. This overlay adds the taxonomy and excluded-actor defaults for non-blockchain software. If the project is non-blockchain, the smart-contract overlays do **not** apply — CWE + OWASP + CVSS are sufficient.

## Classify the bug

Tag every confirmed finding against both **CWE** and **OWASP Top 10:2021** — it sharpens severity reasoning and makes the known-issue search (CVE/advisory lookup) far more effective.

**OWASP Top 10:2021** — A01 Broken Access Control · A02 Cryptographic Failures · A03 Injection · A04 Insecure Design · A05 Security Misconfiguration · A06 Vulnerable & Outdated Components · A07 Identification & Authentication Failures · A08 Software & Data Integrity Failures · A09 Security Logging & Monitoring Failures · A10 SSRF.

**High-frequency CWEs** (2024 CWE Top 25 — use the exact CWE-ID in `reasoning` so a human can cross-map to advisories): CWE-79 XSS · CWE-787 Out-of-bounds Write · CWE-89 SQL Injection · CWE-352 CSRF · CWE-22 Path Traversal · CWE-125 Out-of-bounds Read · CWE-78 OS Command Injection · CWE-416 Use After Free · CWE-862 Missing Authorization · CWE-434 Unrestricted Upload · CWE-94 Code Injection · CWE-20 Improper Input Validation · CWE-77 Command Injection · CWE-287 Improper Authentication · CWE-269 Improper Privilege Management · CWE-502 Deserialization of Untrusted Data · CWE-200 Information Exposure · CWE-863 Incorrect Authorization · CWE-918 SSRF · CWE-476 NULL Pointer Dereference · CWE-798 Hard-coded Credentials · CWE-190 Integer Overflow · CWE-400 Uncontrolled Resource Consumption · CWE-306 Missing Authentication.

## Excluded-actor defaults

Reject (node 3 of the decision tree) unless the project's scope docs explicitly make the actor untrusted:

- A trusted operator/admin/root acting maliciously (privileged-actor rule).
- An attack requiring leaked credentials/keys with no additional bug to obtain them.
- Physical access, a compromised developer machine, or a malicious dependency the project did not introduce — unless supply-chain integrity is explicitly in scope.
- Self-inflicted user error (a user phishing themselves, pasting their own secret).
- **The developer themselves on their own input** in a project that documents distinct trusted vs. untrusted modes (compiler/linter/formatter/SDK): the default mode is for trusted developer input, and "harm" the developer suffers from their own source is not an attack. Treat as excluded-actor for severity ≥ Medium unless the project's scope docs name developer-side mistakes as in-scope.

### Trust-mode decomposition (developer tooling)

Many CLI tools, libraries, compilers, and language servers document **two distinct trust modes** — a default mode that assumes trusted developer input, and a hardened/sandboxed mode for untrusted input (`Lessish.hardened()`, `--sandbox`, `safe_mode=True`, `eval=False`, etc.). Before assigning severity, you **MUST** decompose the bug's required trust mode and write the decomposition in the Investigation section:

1. **Which API surface does the attacker invoke?** (`compile()` / `hardened().compile()` / CLI `format` / `parse()` / linter rule / …) — name the exact entry point.
2. **Who controls the input in realistic deployments of that API?** Walk the project's documented user flows (`product/api-and-security.md`, `flows.md`, README usage section) and identify the controlling party for each.
3. **In which trust mode is the bug reachable?** Default (trusted input) only / hardened (untrusted input) only / both.
4. **If default-mode-only**: the attacker is the developer themselves. Apply the excluded-actor rule above unless the project explicitly accepts developer-side mistakes as a security concern. Cap severity at **Low** even when confirmed.
5. **If hardened-mode-only**: list every other locked control in that mode. For the proven bypass to grant a capability, walk forward past every one of those gates with concrete trigger values and show the gate fails to fire. If the *next* gate kills the capability, the bug is defense-in-depth — cap severity at **Low**.
6. **If both modes**: assess each separately; severity is the higher of the two.

The single most common severity-inflation pattern this skill produces is treating "the buggy line executes" as "the attacker gains a capability," skipping steps 4–6. Don't.

## Fabrication tells (general harness)

The 22-item checklist maps onto general test doubles like this — scrutinize when a green result hinges on:

- A **mock/stub** of the authn/authz layer, the input validator, or the sanitizer that the real request would pass through (checklist B/C). A handler tested by calling it directly, bypassing the middleware chain that runs in production, is the web equivalent of an in-process privileged shortcut.
- A **fixture** that seeds the DB/session into a state the application's own flows can't reach (a session already authenticated as another tenant; a row that violates a DB constraint) — checklist A.
- A test client that sends a request the real **router/framework would reject** before the handler (malformed content-type, oversized body, a header the gateway strips) — checklist B item 8.
- An assertion on a value the test itself wrote, or on "got a 200" without checking the response actually leaked/mutated the protected resource — checklist F item 19/20.

### Extrapolation tells — the PoC measures the defect but the report extrapolates the harm

The 22-item checklist catches a *test* that is rigged. These tells catch a *narrative* that is rigged on top of an honest test. They are not in the 22-item list because the test itself is unobjectionable; the problem is the leap from "this trigger produces this output" to "therefore impact X." Flag any of these and downgrade or reject the impact claim, not the defect claim:

- **PoC trigger is a hand-crafted minimal pattern; the report claims "all users affected."** The test proves the defect exists on the crafted pattern. It does *not* prove the pattern occurs in real codebases. Require evidence of trigger rate (a sweep across the project's conformance corpus, real-world fixtures, or the project's existing test suite) before accepting "core functionality breaks for everyone."
- **PoC asserts the broken thing is broken, the report claims "silent" or "no diagnostic."** Verify silence by running the trigger through the project's full production pipeline (CLI exit code, logs, warnings) — not by checking the test didn't print anything. Many bugs surface as warnings the unit test discards.
- **PoC demonstrates bypass-of-bypass-of-bypass.** Each layer of "if only the attacker also did X, then Y…" is hypothetical unless that X is concretely demonstrated end-to-end. Stop at the first hypothetical and re-cap severity.
- **PoC measures a state mutation the report frames as "irreversible / permanent."** Reversibility is about *the deployment*, not the test. Source files mutated by a linter are reversible via git; cache files mutated are reversible by deletion; on-chain state is genuinely irreversible. Match the framing to reality.
- **PoC is on trusted-mode input but the report frames "attacker."** Per "Trust-mode decomposition" above, the attacker in default mode of a developer tool is the developer. Reject "anonymous external attacker" framing whenever the trust mode is default.

### Threat-model audit ("show me the money")

After the fabrication audit (Phase 3) and *before* impact assignment, force concrete answers to:

1. **Who is the named attacker?** Not "an adversary" — a role: anonymous internet user POSTing to an embedder's `/render` endpoint; a malicious package author publishing a Less file; a developer running `lessish format` on their own working tree; etc. If you cannot name them, the bug has no attacker.
2. **What do they gain?** A concrete asset, a dollar amount, exfiltrated data with a known sensitivity class, or "developer wastes N minutes recovering from a git revert." Quantify or the harm is hypothetical.
3. **What does it cost them?** Capital, time, prerequisite access, infrastructure (private mempool, GitHub org admin, leaked key). A negative-expected-value attack is `unlikely` at best and rarely worth confirming.
4. **What is the population of vulnerable deployments?** All hardened-mode embedders / all CLI users / one developer who happens to use feature X with quirk Y. A bug affecting "anyone who writes `:not(.a>.b)`" is narrower than "anyone who compiles a stylesheet."

If the answer to (2) reduces to "nobody gains anything meaningful" or to (4) reduces to "a vanishing fraction of users," set `status: challenged` regardless of how green the PoC is, or downgrade severity per the rubric. Record the four answers in the Investigation section.

## Impact-threshold guidance

Real security property violated (auth bypass, data exposure, integrity corruption, injection with effect) **in a trust mode where the attacker can actually invoke the API** → at least Medium. Code-quality, missing defense-in-depth, theoretical-only, "incorrect vs. spec but no security/data consequence," or "real bug but trust-mode-bounded to the developer's own input" → **Low / QA**. A crash/DoS that is single-occurrence and self-healing, with no time-sensitive function affected, is not Medium on its own.

For developer tooling (compilers, linters, formatters, language servers, SDKs), the full tier ladder lives in `${CLAUDE_PLUGIN_ROOT}/skills/assessment/references/severity-rubric.md` §"Developer-tooling and library impact tiers" — read it before assigning Medium or above. Three rules summarize it:

1. **Oracle parity divergence** on a rare pattern with no security consequence → **Low**.
2. **Linter/formatter mutates source** on a rare valid pattern, visible in git diff, default tool not invoked on untrusted input → **Low** even when irreversibly corrupting the file.
3. **Hardened-mode bypass** that grants no marginal capability (the next gate kills it; the function it would re-enable is separately disabled) → **Low / defense-in-depth**.

## Oracle-parity tier (compilers, transpilers, formatters)

If the project documents a **reference implementation it targets** (e.g. less.js for lessish, the C reference compiler for a transpiler, Prettier's output for a formatter), bugs framed as "divergence from the oracle" form their own tier:

- **Rare-pattern divergence** (the pattern is not in the documented conformance corpus, not in the project's existing test suite, and a reasonable real-world stylesheet would not contain it) → **Low**. The maintainer's expected response is "accept the divergence" or `wontfix`.
- **Common-pattern divergence** affecting visible output for typical inputs (in the corpus, in framework idioms, in the project's own examples) → **Medium**.
- **Divergence that opens a security property** in untrusted-mode (output is parsed as different markup, opens XSS, opens injection) → severity per the security impact, *not* per the parity dimension.

Oracle parity is not security. Do not assign `VI:H` for an output-correctness divergence unless the divergence concretely admits a security violation.
