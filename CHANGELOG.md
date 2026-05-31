# Changelog

Design log for the qa-* skills experiment. Each entry captures the **hypotheses** under test, not the concrete edits — those live in git history.

---

## 2026-05-12 — Backtest #1: public C4 audit (2 mediums + 9 lows)

**Trigger.** Ran qa-find-bugs against a finished audit with known paid findings. 0 / 2 mediums filed; one low filed, not in the paid set. Both missed mediums were *correctly characterized* in `@qa-review` annotations — and never became issue files.

**Root-cause hypothesis.** The bug-finder is doing two jobs: (a) find bugs, (b) judge scope / known-issue relevance. Job (b) defaults to suppression — near any "out-of-scope" or "previously reported" signal, the bug-finder talks itself out of filing. The framework looked like it was failing at finding; it was actually failing at filing.

### Ideas under test

1. **Separate reporter from judge.** Bug-finder = pure reporter, files everything. Investigator inherits scope-relevance + dedup as a new responsibility. Prediction: zero suppression at the bug-finder boundary; filters become auditable (filed issue with `out-of-scope` status) instead of invisible (annotation that says "decided not to file").

2. **`out-of-scope` is orthogonal to severity.** A high-impact bug whose blast radius lies outside the review surface is still high-impact. What changes is the *verdict*, not the *severity*. New terminal status, severity unchanged.

3. **Scope is user input, not project-inferred.** Project-level scope manifests / "ineligible" lists become informational context only. The user defines `{{SCOPE}}` at invocation time and it is authoritative. Onboarding records what the project claims but writes no imperatives.

4. **Out-of-scope dependencies stay on the call-graph.** Scope is a *reporting* boundary, not a *reading* boundary. When in-scope code transitively reaches out-of-scope files, those files get read, annotated, and bugs whose effect surfaces in-scope get filed.

5. **Explorer's concrete suspicions bind the bug-finder.** When the explorer phrases a target as a *question to verify* (not a finding), the bug-finder owes either an issue file or a `@qa-review: reviewed` with a *specific* citation refuting the suspicion. Generic dismissals don't discharge.

### Open questions to test in next iteration

- Will (1) cause issue-file inflation that overwhelms the investigator? If yes, the investigator's filter quality (especially `out-of-scope` calibration) becomes the new bottleneck.
- (4) potentially expands the per-target reading surface a lot. Does the bug-finder still fit in its context window on real audits, or do we need explicit caps?
- (5) only fires when the explorer writes hypothesis-shaped targets. Does the explorer reliably produce them, or do most targets stay shapeless open prompts?
- Did **not** introduce a Solidity-specific boundary-semantics playbook (epoch arithmetic, inclusive lookups, snapshot-vs-TWAB) — that was in the draft plan and pulled. Open question whether a domain playbook would have caught the second medium independently of (1)+(4)+(5).

**Not yet validated.** Re-run qa-find-bugs on the same backtest with `.qa/issues/` + `.qa/targets.md` reset, compare output against the paid findings.
