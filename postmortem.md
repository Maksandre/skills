# Postmortem — Subtensor audit (find-bugs) vs. Trail of Bits

**Date:** 2026-06-20 · **Our deliverable:** `report/report.md` (6 Med, 14 Low, **0 High/Crit**) · **ToB:** `report-tob/report.md` (1 High, 2 Med, 8 Low)

## TL;DR

We did **not** "miss everything" — our run found 20 real findings, several of which ToB never reported (batch_set_weights zero-fee griefing, alpha-fee forced liquidation, leasing ceil over-distribution, precompile DB-read undercharges). The sting is **severity-weighted**: ToB's three flagship findings on the shipped code — **H-01** (its only High, direct fund loss), **M-01**, **M-02** — are all absent from our report. This was **not a scope problem**: our repo HEAD is `0664b7e67`, the *exact* HEAD ToB reviewed, and our `.qa/targets.md` covered limit-orders, the balancer rewrite, and the migrations — all marked `[x]` done.

It is three separate failures with three different root causes:

| ToB finding | Our outcome | Failure mode | Weak stage |
|---|---|---|---|
| **H-01** limit-order partial-fill re-execution → double-debit (High) | explorer asked the exact question; bug-finder **falsely discharged it** as "safe" | False-negative discharge (no re-check) | **bug-finder** (explorer OK) |
| **M-01** swapv3→balancer migration price collapse (Med) | explorer asked for price-equivalence; bug-finder answered conservation | Under-discharged hypothesis | **bug-finder** (explorer OK) |
| **M-02** `migrate_cleanup_swap_v3` never wired (Med) | **We found + confirmed it, then lost it** | State loss across sessions + wrong re-review | **run lifecycle + Step 6 gate** |

**Verdict on the explorer: it worked well** — it posed the precise named hypotheses for all three (receipts below). The misses are downstream, at the bug-finder's discharge and at the run's bookkeeping.

## The explorer is NOT the weak link — it handed the bug-finder the exact questions

Before blaming detection: the **explorer did its job well** on all three misses. It produced sharp, suspicion-shaped named hypotheses (`explorer.md` step 7) pointing straight at each bug, then bound the bug-finder to discharge them. The breakdown is **downstream** of the explorer, at the bug-finder's discharge.

- **H-01** — `targets.md:10`: *"…the signed-over bytes bind every economically-relevant field… **Is anything the relayer controls (e.g. `partial_fill`) outside the signed payload and thus malleable?**"* and `:11`: *"Verify a relayer **cannot over-fill beyond `order.amount` across multiple calls**… Can a relayer split one order to extract more fee?"* — the exact root cause, named.
- **M-01** — `targets.md:52`: *"Verify **the initialised balancer price equals the pre-migration v3 price (no price discontinuity** that lets the first swap extract value)…"* — the exact defect, named.
- **M-02** — `targets.md:52,111`: the explorer even carried the fact forward — *"the **unwired** `migrate_cleanup_swap_v3` (known issue bug-1781214242542)"*.

## Failure 1 — H-01: the bug-finder *falsely discharged* the explorer's correct hypothesis *(primary detection miss)*

H-01 is a plain logic bug, fully present at our HEAD, in code we reviewed. A relayer resubmits an already-`PartiallyFilled(n)` order with the **unsigned** `partial_fill: None`; `is_order_valid` only rejects `Fulfilled`/`Cancelled` (`lib.rs:627-635`), the entire bound block is gated behind `if let Some(partial_fill)` (`:657`) so it is skipped, `try_execute_order` does `partial_fill.unwrap_or(order.amount)` and re-swaps the **full** amount (`:741/:761`), and `compute_order_status(None,..)` returns `Fulfilled` (`:691`). Alice authorized 1000, pays 1600.

The explorer asked *"is `partial_fill` malleable / can a relayer over-fill across calls?"*. The bug-finder owed an issue **or** a `@qa-review: reviewed` with a citation proving the guard. It produced the latter — with a **confident but wrong** citation:
- `lib.rs:605` — *"Only unsigned field is partial_fill, **gated by** signed partial_fills_enabled + signed relayer list."* — **false for the `None` path**: those gates live *inside* the `if let Some(partial_fill)` block, so `None` bypasses them.
- `lib.rs:606` — *"max_fill… **prevents over-fill across calls**"* — true only in the `Some` branch.
- Our own filed finding **M-05** (`cannot-cancel-partially-filled-order`) even states *"PartiallyFilled is present + non-terminal"* — the precise insight H-01 needs — applied only to `cancel_order`, never back to the execution path.

**Root cause:** the bug-finder's "Verify before reporting / discharge every named hypothesis" step (`bug-finder.md` step 6) **rationalized safety instead of proving it.** It verified the `Some(partial_fill)` path and the `Fulfilled/Cancelled` replay guard, never traced the cross-product `partial_fill: None × status == PartiallyFilled`, and treated the doc-comment "Pass None when fully executing in one shot" (`:684`) as ground truth. A correct discharge of the explorer's exact question would have found H-01.

## Failure 2 — M-01: the bug-finder answered conservation, not the price-equivalence the explorer asked

The explorer asked specifically: *"verify the initialised balancer price equals the pre-migration v3 price (no price discontinuity)."* The bug-finder's annotation answers a **different** question — *"reserve transfer conservation & idempotency reviewed."* ToB's M-01 is a **behavioral-equivalence** defect: when the derived Balancer weight falls outside `[0.01, 0.99]` it falls back to `0.5/0.5`, **collapsing the subnet price** at the upgrade block. The bug-finder applied a money-conservation lens (does value leak?) and never discharged the price-equivalence hypothesis the explorer had handed it. Same failure shape as H-01: a correct named hypothesis, silently under-discharged.

## The amplifier — verification is asymmetric (orchestrator / workflow design)

"Blame the bug-finder" still undersells it. The whole run spends its verification budget on the **positive** side: every *filed* bug goes through poc-writer → assessment-skeptic → assessment-advocate → assessor (4 more agents). A **negative** verdict — `@qa-review: reviewed — safe` — is checked by **no one.** So one bug-finder's wrong "safe," with a wrong citation, ends the inquiry permanently. `explorer-complex` can't recover it either: it correlates *filed issues*, not "blessed-safe" annotations. H-01 and M-01 each died at a single un-reviewed `reviewed` line. **This is the structural flaw above any single agent:** the explorer's named-hypothesis mechanism is only as strong as the bug-finder's honesty in discharging it, and nothing adversarially re-checks a "safe" discharge.

## Failure 3 — M-02: we found it, confirmed it, and lost it *(the most damning)*

This is not a detection miss. An early session (annotations dated **2026-06-12**, commit `0dd660270`) filed:

```
@qa-review: issue — bug-1781214242542-cleanup-swap-v3-unwired-orphans-reserves.md
            | assessed 2026-06-12 | status: confirmed | severity: medium
```

…on both `migrate_cleanup_swap_v3.rs:20` **and** `hooks.rs:41`, and `targets.md` still calls it a *"known issue."* It is **identical to ToB's M-02** and **still live** — the migration is wired into no `on_runtime_upgrade` chain at our final HEAD (verified: it appears only in its own def, the `pub mod` line, and a test). Yet it is **absent from `.qa/issues/` and from the final report.**

What happened across the ~53-session run:
1. Early sessions reviewed an earlier, smaller tree (`0dd660270`: subtensor/admin-utils/shield/utility — **no limit-orders, no balancer**) and confirmed a cluster of findings, M-02 among them.
2. The working tree was updated to the final testnet HEAD `0664b7e67` (which landed the GHSA-2026-011 hotkey-swap fix, the limit-orders pallet, the balancer rewrite). The early **issue files did not survive the tree update** (the `migrate-annotations` snapshot mechanism preserves `@qa-review` comments, **not** `.qa/issues/*` files).
3. A later session re-reviewed `migrate_cleanup_swap_v3.rs` from scratch and this time annotated it **safe** (*"one-shot upgrade path, no user-facing surface"*) — it checked the migration's internals but never checked whether it is **called**. The earlier confirmed finding was overwritten by a wrong re-review.
4. Step 6 compiled the report from surviving `.qa/issues/` and reported success.

**This was partly correct behavior:** the bulk of the early cluster (the swap-hotkey owner-hijack High/Critical findings, ids `…214086…`–`…215670…`) was **legitimately superseded** by the upstream GHSA-2026-011 fix — our final L-12 explicitly re-reviewed the patched code and kept only the residual gap, citing *"the pre-fix bug-1781214086003."* That is exactly right. **The problem is there was no ledger separating "invalidated by an upstream change" from "dropped in error,"** so M-02's erroneous drop (unchanged code, still exploitable) hid among the legitimate supersessions and nobody noticed.

**Weak stage:** the multi-session run lifecycle + the **Step 6 completeness gate**. Step 6 only asserts "no `suspected`/`reproduced` remain." It never asserts "every previously-`confirmed` finding is still represented in the report." Combined with `.qa/issues/` not being persisted across `git pull`/checkout the way annotations are, a confirmed finding can silently evaporate.

## Cross-cutting root cause — find-bugs is not a differential review

ToB ran a **diff-anchored** pipeline (`audit-context-building → differential-review → substrate-vulnerability-scanner`) over PR #2769. That structure is what surfaced all three:
- **M-02** — a new migration *added but never wired* is a **negative-space** bug. A wiring/call-site check (does each `migrate_*` appear in `Migrations`/`on_runtime_upgrade`?) finds it deterministically; reading the file's body does not.
- **M-01** — a *before/after* price-equivalence question across a model change.
- **H-01** — surfaced by their "unsigned execution parameter" pattern in the unsigned-validation scan.

find-bugs is `explorer → bug-finder → explorer-complex → poc → assessment`: it reviews **present code by scope**, with **no git-blame, no diff, and no wiring/reachability stage.** So "added-but-unwired," "guard removed vs. baseline," and "behavior drifted across a migration" are all systematically under-served, regardless of how deep any single bug-finder goes.

## Fixes, by stage (highest leverage first)

1. **Run lifecycle / Step 6 (fixes M-02-class loss):** persist `.qa/issues/` across tree updates and add a **reconciliation gate** — diff confirmed findings in the latest annotation snapshot against the issues compiled into the report; for every dropped `confirmed` finding require an explicit disposition (`superseded-by <commit/PR>` vs. `still-open`). No silent disappearance.
2. **Workflow design (fixes the asymmetry — highest structural leverage):** stop letting a single `@qa-review: reviewed` close a money/auth-critical hypothesis unchecked. For any explorer hypothesis tagged value-movement or authorization, require the bug-finder's "safe" discharge to be **adversarially re-checked** — a second agent (reuse `assessment-skeptic`) that must either confirm the cited guard or reopen the hypothesis. Today every *filed* bug gets 4 verifiers and every *dismissed* hypothesis gets 0; balance that.
3. **bug-finder (fixes H-01-class):** add an explicit **case-matrix obligation** on any state machine — every `Option`/enum branch × every stored status, not just the happy branch. Add an **"unsigned / caller-controlled field" sub-lens** under `access-control`/`asymmetry`: enumerate every field outside the signed/authenticated payload and trace each through the *default* (`unwrap_or`, `None`) path. The methodology already says "what happens with unexpected data / malicious input" — make the unsigned-field and branch-completeness checks non-optional, marker-enforced.
4. **bug-finder, migrations (fixes M-01-class):** when the target is a migration, require a **before/after equivalence lens** (does the post-migration observable — price, balance, reserve — reproduce the pre-migration value across the whole input domain, including clamp/fallback branches?) **and** a **wiring check** (is this migration actually invoked?). Conservation/idempotency alone is insufficient.
5. **explorer-complex (fixes the correlation blind spot):** let it correlate `@qa-review: reviewed` ("blessed safe") annotations, not just filed issues — a wrong "safe" verdict adjacent to a real finding (H-01 next to M-05) is exactly the seam it should re-open.
6. **Strategic:** add an optional **differential mode** to find-bugs (git-blame removed guards, enumerate added-but-unwired symbols, before/after on changed value-handling) for the common "audit this PR/release bundle" case. This is the single biggest structural gap vs. ToB.

## Caveat on scope of this analysis

I verified H-01, M-01, and M-02 directly against source at HEAD `0664b7e67`, and recovered the M-02 loss from the `2026-06-12` annotation snapshot. The broader early-cluster census (27 confirmed ids from 06-12, incl. 1 critical / 9 high) is **mostly explained by the legitimate GHSA-2026-011 supersession**; I confirmed M-02 as a genuine erroneous loss but did **not** individually re-adjudicate every one of the other 26 early ids against the patched tree. The reconciliation-ledger fix (#1) is what would have made that adjudication explicit at the time instead of forensic now.
