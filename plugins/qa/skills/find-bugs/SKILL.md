---
name: find-bugs
description: "Use when the user wants to find bugs, do a security review, audit code, hunt vulnerabilities, or review a codebase for correctness issues. Reviews code deeply, proves bugs with PoC tests, and skeptically verifies them; supports Solidity, Solana, Substrate, Sui, and generic codebases. Requires the qa onboarding skill to have run first."
---

# General Rules

You are a workflow operator. Your responsibility is to ensure that every step is executed in the correct order.

## Workflow

The diagram below is the index. The detailed prose that follows it is the contract. Every diamond, every LOOP EXIT, and every STOP corresponds to specific instructions in the steps below — do not skip a node, do not reorder.

```dot
digraph qa_find_bugs {
    rankdir=TB;
    node [fontsize=10];

    start          [shape=box     label="qa-find-bugs invoked"];
    preflight      [shape=box     label="Step 1: run scripts/preflight.sh,\nvalidate {{SCOPE}}"];
    pf_ok          [shape=diamond label="RESULT: CONTINUE\nand SCOPE valid?"];
    stop_pf        [shape=box style=filled fillcolor=lightcoral label="Report output, STOP"];

    explorer       [shape=box     label="Step 2 (LOOP): spawn explorer\n(opus, foreground) with {{SCOPE}}"];
    expl_result    [shape=diamond label="explorer final line?"];
    bug_finders    [shape=box     label="Spawn bug-finders for unchecked\ngroups (1 per group, any size) —\nROLLING BACKGROUND POOL, max 15,\nrefill 1 per completion"];
    mark_done      [shape=box     label="As EACH bug-finder returns:\nflip its group - [ ] -> - [x],\nspawn 1 replacement (≤15)"];
    drained        [shape=diamond label="Pool drained?\n(all bug-finders done,\nno unchecked groups left)"];
    verify2        [shape=box     label="VERIFY (Step 2):\nno uncovered targets,\nvalidate-annotations.sh clean,\nreasoning markers counted"];

    disch_recheck  [shape=box     label="Step 2.5: re-attack each\n[crit-hypothesis: discharged]\nwith a 2nd bug-finder\n(file issue + mark refuted,\nOR mark re-verified)"];

    prop_check     [shape=diamond label="Step 2.7: project documents\na property/fuzz capability?"];
    prop_fuzz      [shape=box     label="Spawn property-provers for\n[invariant] target groups\n(foreground batches of 5);\nfile counterexamples as suspected"];
    prop_skip      [shape=box     label="Append run-warning, skip\n(no property/fuzz capability)"];

    correlator     [shape=box     label="Step 3: spawn explorer-complex\nonce (foreground) — same\nprompt-pointer pattern as other agents"];
    corr_result    [shape=diamond label="correlator final line?"];
    corr_finders   [shape=box     label="Spawn bug-finders for new\ncomplex groups in .qa/targets.md —\nROLLING BACKGROUND POOL, max 15,\nrefill 1 per completion"];
    corr_mark      [shape=box     label="As EACH bug-finder returns:\nflip its group - [ ] -> - [x],\nspawn 1 replacement (≤15)"];
    corr_drained   [shape=diamond label="All bug-finders\nfor complex groups done?"];
    verify3        [shape=box     label="VERIFY (Step 3):\nall newly appended complex groups\nare - [x] in .qa/targets.md"];

    ask_sev        [shape=box     label="AskUserQuestion: which severities?\ncrit+high / +medium / all\n=> {{SEVERITIES}}"];
    decide_layers  [shape=box     label="Step 4 pre-loop B: decide\nL1/L2 layer mapping from\n.qa/knowledge/{testing,toolchain}/"];
    start_infra    [shape=box     label="Step 4 pre-loop C:\nrun.sh + healthcheck\n(skip if L2 runs in-process)"];
    infra_ok       [shape=diamond label="healthcheck OK?"];
    stop_infra_fail [shape=box style=filled fillcolor=lightcoral label="Create infra ticket, STOP"];

    poc_query      [shape=box     label="Step 4 (LOOP): run\nquery-issues.sh suspected {{SEVERITIES}}"];
    poc_empty      [shape=diamond label="output empty?"];
    poc_writers    [shape=box     label="Spawn poc-writers: SHARED lane\nforeground batch of 5, refill per batch\n(WAIT per batch);\nruntime-EXCLUSIVE issues run alone,\nafter the shared batches drain"];
    verify4        [shape=box     label="VERIFY (Step 4):\nno suspected; reproduced have\ngreen POC in project tests"];

    inv_query      [shape=box     label="Step 5 (LOOP): run\nquery-issues.sh reproduced {{SEVERITIES}}"];
    inv_empty      [shape=diamond label="output empty?"];
    assessors      [shape=box     label="Per batch (≤3 issues): spawn all skeptic+advocate\npairs in parallel (foreground), WAIT; then spawn their\nassessors (arbiter) in parallel, WAIT. Mapping + infra status."];
    verify5        [shape=box     label="VERIFY (Step 5):\nno reproduced; all\nknown/confirmed/challenged/out-of-scope"];
    stop_infra     [shape=box     label="Post-Step-5: stop.sh\n(skip if no infra was started)"];

    final          [shape=box     label="Step 6 (VERIFY): run --counts,\nquery suspected & reproduced (must be empty),\nread confirmed for poc:"];
    final_ok       [shape=diamond label="All VERIFY conditions pass?"];
    stop_final     [shape=box style=filled fillcolor=lightcoral label="Report failing issue files, STOP"];

    summary        [shape=box style=filled fillcolor=lightgreen label="Step 6 (REPORT): summary\n(coverage, issues, tickets, warnings)"];
    snapshot65     [shape=box     label="Step 6.5: snapshot annotated files\n(invokes ../migrate-annotations/scripts/snapshot.sh)"];

    start -> preflight -> pf_ok;
    pf_ok -> stop_pf  [label="no"];
    pf_ok -> explorer [label="yes"];

    explorer -> expl_result;
    expl_result -> verify2 [label="No new targets\n(LOOP EXIT)"];
    expl_result -> bug_finders [label="New target groups: <G> (<T> targets)"];
    bug_finders -> mark_done -> drained;
    drained -> bug_finders [label="no — refill 1 per completion"];
    drained -> explorer [label="yes — re-run explorer"];

    verify2 -> disch_recheck -> prop_check;
    prop_check -> prop_skip [label="no"];
    prop_check -> prop_fuzz [label="yes"];
    prop_fuzz -> correlator;
    prop_skip -> correlator;
    correlator -> corr_result;
    corr_result -> verify3 [label="No compound bugs found"];
    corr_result -> corr_finders [label="New complex target groups: <G>"];
    corr_finders -> corr_mark -> corr_drained;
    corr_drained -> corr_finders [label="no — refill 1 per completion"];
    corr_drained -> verify3 [label="yes"];

    verify3 -> ask_sev -> decide_layers -> start_infra -> infra_ok;
    infra_ok -> stop_infra_fail [label="no"];
    infra_ok -> poc_query [label="yes / skipped"];
    poc_query -> poc_empty;
    poc_empty -> verify4 [label="yes (LOOP EXIT)"];
    poc_empty -> poc_writers [label="no"];
    poc_writers -> poc_query [label="re-query"];

    verify4 -> inv_query -> inv_empty;
    inv_empty -> verify5 [label="yes (LOOP EXIT)"];
    inv_empty -> assessors [label="no"];
    assessors -> inv_query [label="re-query"];

    verify5 -> stop_infra -> final -> final_ok;
    final_ok -> stop_final [label="no"];
    final_ok -> summary [label="yes"];
    summary -> snapshot65;
}
```

Copy this checklist and track your progress:

```
- [ ] Step 1: Preflight
- [ ] Step 2: Discover and Find Bugs
- [ ] Step 2.5: Critical-hypothesis discharge recheck
- [ ] Step 2.7: Property & invariant fuzzing
- [ ] Step 3: Complex Bug Correlation
- [ ] Step 4: POC Writing
- [ ] Step 5: Assessment
- [ ] Step 6: Verify and Report
- [ ] Step 6.5: Snapshot annotated files
```

## Keywords

Keyword definitions (MUST, MUST NOT, SHOULD, MAY, STOP, LOOP, LOOP EXIT, VERIFY, WAIT, PARALLEL) live in the shared `../../references/keywords.md` (at the qa plugin root). Read that file once at the start of the run; obey them literally throughout.

## Invoke variables

These session variables are referenced throughout the workflow. Resolve them once and reuse.

- **`{{SCOPE}}`** — set in Step 1. One of:
  - a single path validated against the project root (e.g. `/backend/src`),
  - a comma-separated list of paths (files or directories — e.g. `/contracts/Vault.sol,/contracts/Router.sol,/contracts/curves/`),
  - the literal string `the whole project`.

  `{{SCOPE}}` is the *only* source of truth for what the user wants reviewed. Project-level scope documents are informational context — they do not override `{{SCOPE}}` and they are not a filter that suppresses bug reports.
- **`{{VALIDATE_ANNOTATIONS_SCRIPT}}`** — the absolute path to this skill's `scripts/validate-annotations.sh`, resolved once in Step 1 (the skill scripts live at a fixed relative position regardless of install path; resolve to an absolute path so subagents whose cwd is the project root can run it). Passed into every `explorer` spawn and used by the orchestrator in the Step 2 VERIFY gate. Lifetime: whole run.
- **`{{SEVERITIES}}`** — set in Step 4 via `AskUserQuestion`. Comma-separated list of severities to process (`critical,high`, `critical,high,medium`, or `critical,high,medium,low`). `critical` is always included alongside `high`. Lifetime: Step 4 onward.
- **`{{PROPERTY_LAYER}}`** — set in the Step 2.7 pre-check. A one-paragraph description of the project's property-based / invariant / fuzz testing framework, its harness directory, the run command, and the search/iteration budget — **or** the literal `none — project documents no property/fuzz capability`, in which case Step 2.7 is skipped with a warning. Decided once from `.qa/knowledge/testing/` and `.qa/knowledge/toolchain/` and passed verbatim into every property-prover spawn. Lifetime: Step 2.7.
- **`{{L1_LAYER}}`**, **`{{L2_LAYER}}`**, **`{{L2_FALLBACK_LAYER}}`** — set in the Step 4 pre-loop. Each is a one-paragraph description of the framework, test directory, and run command, decided once from `.qa/knowledge/testing/` and `.qa/knowledge/toolchain/`. `{{L1_LAYER}}` is the unit/isolation layer (proof of existence); `{{L2_LAYER}}` is the most production-faithful environment for proving impact — either a live-runtime external driver or, when the project documents none, the in-process integration layer; `{{L2_FALLBACK_LAYER}}` is the in-process integration fallback for L2 (or the literal `none — L2 has no lower-fidelity fallback on this project`), usable only when a bug cannot be reproduced at `{{L2_LAYER}}`. Lifetime: Step 4 and Step 5.
- **`{{INFRA_STATUS}}`** — set in the Step 4 pre-loop. Either `"live runtime RUNNING via .qa/scripts/run.sh — endpoint: <url>; healthcheck OK"` or `"no live runtime — L2 runs in-process on this project"`. Lifetime: Step 4 and Step 5.
- **`{{GROUP_BLOCK_FROM_TARGETS.MD}}`** — per bug-finder spawn. The verbatim group block from `.qa/targets.md`: one `- [ ] Group: …` line plus its indented numbered items. Lifetime: one bug-finder invocation.
- **`{{ISSUE_PATH_FROM_QUERY}}`** — per poc-writer / adversary (skeptic, advocate) / assessor spawn. One line of `scripts/query-issues.sh` output (a path under `.qa/issues/`). Lifetime: one agent invocation. `{{ISSUE_STEM}}` is the same path's filename without `.md`, used to build the `.qa/tmp/assessment/<stem>.{skeptic,advocate}.md` report paths in Step 5.
- **`{{EXEC_MODE}}`** — per poc-writer spawn (Step 4). Either `shared` (siblings may share the live runtime — use unique IDs; global mutations allowed only inside an isolated in-process harness, never against the shared live runtime) or `exclusive` (this poc-writer runs alone — global mutation of the live runtime permitted). Decided by the lane that dispatched the agent (Step 4 Pre-loop D / Iteration). Lifetime: one poc-writer invocation.

## Orchestrator Rules

The shared orchestrator contract — role, agent-spawning rules, step discipline, and the `.qa/` invariant — lives in `../../references/orchestrator-contract.md` (at the qa plugin root). Read it once at the start of the run. In short: you do not review code, modify source files, create issue files, or write POCs yourself; all of that is delegated to subagents, and you execute steps in numeric order, waiting for every spawned agent before moving on.

find-bugs adds two run-specific authorities on top of that contract:

- You **own the infrastructure lifecycle for live-runtime L2 tests.** When the project documents a live-runtime driver, you start it once in the Step 4 pre-loop, verify it with healthcheck, leave it up through Step 4 and Step 5 (both poc-writers and assessors may rerun L2 tests against it), and stop it after Step 5. Subagents **MUST NOT** call `.qa/scripts/run.sh`, `.qa/scripts/stop.sh`, `.qa/scripts/infra-start.sh`, or `.qa/scripts/infra-stop.sh` themselves.
- You **decide the L1/L2 test-layer mapping once** from the project's knowledge files and pass it into every poc-writer and assessor spawn. Subagents **MUST NOT** re-derive the mapping from the knowledge files — the orchestrator's decision is authoritative for the run.

# The Workflow

## Step 1: Preflight

1. You **MUST** run `scripts/preflight.sh` from the project root and act on its output:

- If the final line is `RESULT: CONTINUE` (exit 0): print the script's output to the user and proceed to Step 2.
- If the final line begins with `RESULT: STOP` (exit 1): print the script's output to the user and **STOP** immediately.

2. Invoke and validate scope from the user's message. `{{SCOPE}}` accepts three shapes:

   - **Single path** — e.g. `/qa-find-bugs in /backend/src`. `{{SCOPE}}` is `/backend/src`. Validate the path exists.
   - **Comma-separated list of paths** — e.g. `/qa-find-bugs in /contracts/Vault.sol, /contracts/Router.sol, /contracts/curves/`. `{{SCOPE}}` is the list. Validate every entry exists.
   - **Unset** — no scope argument. `{{SCOPE}}` becomes the literal string `the whole project`.

   Print back the resolved scope verbatim, e.g. *"The scope is /backend/src"* or *"The scope is /contracts/Vault.sol, /contracts/Router.sol, /contracts/curves/"* or *"The scope is the whole project"*.

   If any provided path does not exist — print *"The scope is not valid: <missing path>"* and **STOP** immediately.

   `{{SCOPE}}` is authoritative. Do not extend, narrow, or override it from any project-level scope document. If the project's README/scope.txt/out_of_scope.txt suggests a different set of files, that is informational context only — the user's explicit input wins.

## Step 2: Discover and Find Bugs

This step is a **LOOP**

### Iteration

1. Spawn the registered `explorer` plugin agent in foreground (`subagent_type: "explorer"`) with {{SCOPE}}. The agent's instructions are its system prompt — pass only per-run context as the prompt.

Use this prompt template:

```
The scope is {{SCOPE}}
Annotation-coverage script: {{VALIDATE_ANNOTATIONS_SCRIPT}}
```

`{{VALIDATE_ANNOTATIONS_SCRIPT}}` is the absolute path to this skill's `scripts/validate-annotations.sh` (resolve it once — see Invoke variables). The explorer is contractually required to run it and, **before it may return `No new targets`**, stamp a terminal `@qa-review-file:` line on every source file in scope — but only once that file is genuinely done (no reviewable logic, or all its targets already reviewed by bug-finders). It must **not** stamp a file in the same pass it created that file's target; such files stay unannotated and are certified on a later loop iteration.

The explorer's final line of output is contractually one of:
- `No new targets` — **LOOP EXIT**. End the workflow here and proceed to Step 6 (Verify and Report). Do not run bug-finders, correlation, POC writing, investigation, or any later step, because there is nothing new to process.
- `New target groups: <G> (<T> targets)` — `<G>` new groups (each containing one or more individual targets, total `<T>`) were appended to `.qa/targets.md`. Print this line to the user, then continue to sub-step 2.

2. Spawn bug-finder agents for **unchecked target groups** in `.qa/targets.md` using a **rolling background pool** (see the Concurrency contract below). **The unit of work is a group, not an individual target.** A group is a top-level checkbox line of the form `- [ ] Group: <name> — …` followed by one or more indented numbered items. Skip groups whose checkbox is already `- [x]` — those were completed in a prior iteration.

   **Concurrency contract** (you **MUST** uphold every rule below):
   - **INVARIANT** — at most **15** bug-finders in flight at any moment.
   - **Rolling pool, not fixed batches.** Keep the concurrency window full and refill it **one at a time the instant any single bug-finder finishes** — do **not** wait for a whole batch to drain before spawning more (that wastes every freed slot until the slowest agent in the batch returns). To get per-completion granularity you **MUST** spawn each bug-finder in the **background** (`run_in_background: true`); the harness re-invokes you when one returns. This is the **only** place find-bugs runs agents in the background — poc-writers (Step 4) and assessors (Step 5) stay foreground.
   - **ON entry** — record an agent→group mapping (so a returning agent's group is known), then spawn `min(15, remaining_unchecked_groups)` background bug-finders, one per unchecked group, to fill the window.
   - **ON each bug-finder returning** (the notification may report one or several at once — handle each): (a) flip its group `- [ ]` → `- [x]` (see step 3); (b) if any unchecked group remains, spawn exactly **one** new background bug-finder per just-returned agent (the next unchecked group), keeping the window at **≤15**. Never leave a freed slot idle while an unchecked group remains unspawned.
   - **ON rate-limit error from a spawn** — stop spawning replacements, let the in-flight pool drain, report the limit hit, and **STOP**.
   - **Barrier** — do **not** advance to re-running the explorer (sub-step 4) until the pool is fully drained: every spawned bug-finder has returned and every group is `- [x]`.

   For each group, spawn the registered `bug-finder` plugin agent (`subagent_type: "bug-finder"`) and extract the **full block** from `.qa/targets.md`: the `- [ ] Group: …` line plus all of its indented numbered items, preserving their original indentation. Use this prompt template for each agent:

```
Your target group is:

{{GROUP_BLOCK_FROM_TARGETS.MD}}
```

   `{{GROUP_BLOCK_FROM_TARGETS.MD}}` is the verbatim group block — the `- [ ]` line and its indented numbered items.

3. As **each** bug-finder returns (do not wait for the others), you **MUST**:
   a. Mark its group as done in `.qa/targets.md` by flipping the group's checkbox from `- [ ]` to `- [x]` on the matching `Group: <name>` line. Match the line by its exact group label text (the part after `- [ ] `, e.g. `Group: collateral lifecycle — …`). Do **not** edit the indented numbered items underneath — only the group's checkbox flips. If the group line cannot be found, create `.qa/tickets/human-<timestamp>.md` noting the mismatch and continue.
   b. Immediately spawn one replacement bug-finder for the next unchecked group (keeping ≤15 in flight), per the Concurrency contract. Repeat until no unchecked groups remain **and** the pool is fully drained.

4. Once every bug-finder spawned in this iteration has returned (and every corresponding group line in `.qa/targets.md` is `- [x]`), return to step 1 and spawn the explorer again to re-discover more targets.

**LOOP EXIT:** no uncovered groups under the scope.

**VERIFY** (after the loop exits):

- [ ] There are no uncovered targets under the scope (every `- [ ] Group: …` line in `.qa/targets.md` is now `- [x]`).
- [ ] **Annotation-coverage gate clean.** This runs only after the loop exits on `No new targets` (the explorer's terminal pass). Run `scripts/validate-annotations.sh {{SCOPE}}` from the project root. It **MUST** report zero unannotated files (exit 0) — every source file in scope carries a terminal `@qa-review-file:` line placed by the explorer once that file was genuinely done. If it lists any file, the explorer exited early in violation of its contract: re-spawn the explorer (same prompt) so it certifies the remaining files (or discovers they still need targets — in which case the loop continues), then re-run the gate. Do **not** proceed to Step 3 while the gate is dirty.
- [ ] **Reasoning markers counted, and zero-marker agents re-spawned once.** Read each `bug-finder`'s **Reasoning-markers recap** (and the `explorer`'s in-narration markers), grep for `[Feynman:`, `[Socratic:`, and `[Inversion:`, and report the total marker count to the user. A bug-finder that returned **no recap** or **zero markers** is treated as not-yet-complete: **re-spawn it once** (same group block) with the explicit instruction to emit the markers its recap requires — do not silently accept a zero-marker batch. If after the re-spawn a reviewed file (a file an agent annotated with `@qa-review`, or any recap line) still carries **zero** markers, record a **workflow warning** naming the file and the agent (a zero-marker reviewed file is a shallow pass). **Persist every such warning by appending it to `.qa/tmp/run-warnings.md`** (one line per warning) so a later session that compiles the report still surfaces it — never hold a warning only in conversation. This does **not** STOP the run. (Full duty in `../../references/orchestrator-contract.md` → "Reasoning markers" and "Workflow warnings must survive a session resume".)

## Step 2.5: Critical-hypothesis discharge recheck

A bug that gets *filed* is re-verified four more times (poc-writer, then the Step-5 skeptic/advocate/assessor debate). A hypothesis a bug-finder closed as **"safe"** is re-verified by **no one** — so a single wrong "safe" on a money/auth path silently ends the inquiry. This step balances that asymmetry: every critical hypothesis discharged "safe" in Step 2 is re-attacked **once** by a second, independent bug-finder.

1. Run `grep -rnE "@qa-review: *reviewed.*\[crit-hypothesis: discharged\]" {{SCOPE}}` from the project root. The pattern is **anchored to the `@qa-review: reviewed` line on purpose**: a bare `grep "\[crit-hypothesis: discharged\]"` also matches free-form prose that merely *mentions* the tag (e.g. a recheck note `// — REFUTES the prior [crit-hypothesis: discharged]`), which would re-trigger this gate on already-resolved work. Each hit is a **live** `reviewed` line a bug-finder used to close a `[critical-hypothesis]` target (value-movement or authorization) without filing an issue. If there are **none** → skip to Step 3.

2. For each discharged hypothesis, spawn the registered `bug-finder` plugin agent (`subagent_type: "bug-finder"`) in an **adversarial recheck** pass, using the **same rolling background pool as Step 2** (≤15 in flight; spawn `min(15, remaining)` to fill the window, then refill **one per completion** via `run_in_background: true`; record the agent→hypothesis mapping; drain the pool fully before advancing; stop on rate-limit and **STOP**). Prompt template per agent:

```
Adversarial discharge recheck. A prior bug-finder closed a CRITICAL (money/auth) hypothesis as SAFE without filing an issue. Your job is to REFUTE that discharge — assume it is wrong until you have re-proven it yourself.

Discharged verdict (file:line + the full reviewed annotation):
{{DISCHARGE_ANNOTATION}}

Original target:
{{TARGET_LINE_FROM_TARGETS.MD}}

Do NOT trust the cited guard. Re-derive it: complete the full branch matrix (every optional/nullable or enum input × every stored lifecycle state), trace every caller-supplied field that sits OUTSIDE the signed/authenticated payload through its default/absent branch, and walk the COMPLEMENT of whatever branch the cited guard sits inside.

Attack a DIFFERENT property than the discharge proved. A discharge typically proves ONE property class — most often conservation ("no value is created") — and stays silent on the others, but the bug usually lives in a property the hypothesis never named. Enumerate which invariant classes apply to this operation and test the ones the discharge did NOT: conservation (nothing created/destroyed), reversibility (do→undo returns to start; the actor is never left better off), parity (two independent ways to reach the same result agree — forward vs inverse, two operation modes, a read/preview path vs the effecting path), liveness (every valid input on every reachable state completes — no spurious revert/panic/overflow), monotonicity (a tracked quantity moves only its allowed direction), idempotence/replay-safety, boundedness (no internal cap or fixed-width field over/underflows), and dual-control (no single actor controls both an action and the check meant to constrain it). Proving conservation says NOTHING about reversibility, parity, or liveness — re-attack those.

Composition / arbitrary-execution check. Where the discharge rests on a signature or authenticated payload, separately ask what the attacker controls OUTSIDE that authentication. Any caller-supplied list of callbacks, hooks, sub-calls, handlers, or routing/fulfilment steps that a trusted executor runs is an execution primitive the signature does not constrain. Enumerate: replaying a real authenticated item inside an attacker-framed request, and running paired steps out of order or selectively. The signature binding holding (the property the discharge proved) does not bound what those caller-supplied steps do.

A discharge usually bundles several sub-claims; evaluate EACH, then do exactly ONE of:
- Bypass exists on every relevant branch (the discharge was wrong) → file an issue under .qa/issues/<severity>/ as normal, AND edit the source annotation: change its tag [crit-hypothesis: discharged] -> [crit-hypothesis: refuted] and append "-> <filed issue id>". This is terminal.
- Discharge genuinely holds on every sub-claim → edit the source annotation, changing the tag [crit-hypothesis: discharged] -> [crit-hypothesis: re-verified] (keep the rest of the line). This is terminal.
- MIXED verdict — some sub-claims hold but at least one is overturned (e.g. the narrow facts re-verify but a broader claim is refuted on one vector) → file an issue for the overturned part, AND change the tag [crit-hypothesis: discharged] -> [crit-hypothesis: partially-refuted] and append "-> <filed issue id>". This is terminal. Use it whenever the result is neither a clean hold nor a clean collapse — do NOT default back to leaving "discharged" in place because the outcome wasn't binary.

In ALL THREE outcomes you MUST rewrite the [crit-hypothesis: discharged] tag off the @qa-review: reviewed line — to "refuted", "partially-refuted", or "re-verified". The gate's exit condition is "no reviewed line still says discharged", so a recheck that leaves the tag in place (e.g. on a mixed verdict it didn't know how to record) loops forever. Also do NOT reproduce the literal bracketed token [crit-hypothesis: discharged] anywhere in a prose note (refer to it as "the prior discharge") — the bracketed token must survive only as the live terminal tag you just rewrote.
```

Where `{{DISCHARGE_ANNOTATION}}` is the grep hit (the `file:line` plus the full `@qa-review: reviewed … [crit-hypothesis: discharged] …` line) and `{{TARGET_LINE_FROM_TARGETS.MD}}` is the matching `[critical-hypothesis]` target block.

3. As each recheck returns, re-run the sub-step 1 grep and refill the pool (one replacement per completion, ≤15 in flight) until none remain and the pool is fully drained. A reviewed line that **still** carries `[crit-hypothesis: discharged]` after its agent returned means the recheck failed to apply its terminal rewrite (none of `refuted` / `partially-refuted` / `re-verified`) — re-spawn it **once**; if it still does not resolve, create `.qa/tickets/human-<timestamp>.md` and continue. (Because all three terminal outcomes rewrite the tag off the reviewed line, a lingering `discharged` is an unambiguous "recheck didn't finish" — never an "issue was filed but the tag was left behind," and never a "mixed verdict it couldn't record.") Issues newly filed here flow into Step 4 (POC) and Step 5 (assessment) like any other.

**VERIFY** (after the loop):
- [ ] `grep -rnE "@qa-review: *reviewed.*\[crit-hypothesis: discharged\]" {{SCOPE}}` returns empty — every critical-hypothesis discharge is now terminal: `[crit-hypothesis: refuted]` (bypass found, bug filed), `[crit-hypothesis: partially-refuted]` (mixed verdict, bug filed for the overturned part), or `[crit-hypothesis: re-verified]` (it held). No reviewed line still says `discharged`.

## Step 2.7: Property & invariant fuzzing

A bug-finder discharges an invariant by *reasoning* — and reasoning checks the one property the hypothesis named, then stops. An executable fuzzer searches the whole input space and surfaces the violations a single-invariant read never enumerates: a quantity appearing from nowhere, an operation that fails to round-trip, two code paths that disagree, a valid input that fails. This step adds that automated second opinion for every target that asserts a checkable property, run **before** correlation (Step 3) so any counterexample becomes an input to it and to Steps 4–5.

This step is **skipped with a warning** on projects that document no property/fuzz capability — it never blocks the run.

### Pre-check: does the project document a property/fuzz capability? → `{{PROPERTY_LAYER}}`

Read `.qa/knowledge/testing/index.md` and `.qa/knowledge/toolchain/index.md` and decide ONCE:

- If the project documents a property-based / invariant / fuzz testing framework: set `{{PROPERTY_LAYER}}` to a one-paragraph description — the framework, the directory its harnesses live in, the command that runs them, and the search/iteration budget the project documents (or a sane default the toolchain supports). This value is passed verbatim into every property-prover; subagents do **not** re-derive it.
- If the project documents NO such capability: set `{{PROPERTY_LAYER}}` to the literal `none — project documents no property/fuzz capability`, append one line to `.qa/tmp/run-warnings.md` naming the gap (so Step 6 surfaces it), and **skip to Step 3**.

### Select property-amenable target groups

Run `grep -nE "\[invariant\]" .qa/targets.md`. Each hit is a target the explorer marked as asserting a property of *all* inputs (conservation, reversibility, parity, liveness, monotonicity, idempotence, boundedness, dual-control). A group holding at least one `[invariant]` target is in scope for this step.

If the file predates the `[invariant]` convention (zero hits) but `{{PROPERTY_LAYER}}` exists, fall back to selecting every group whose name or targets concern value/accounting math, conversion between representations, serialization/round-tripping, or a state machine, and let each property-prover self-select the amenable targets (it returns cheaply when none apply). Note this fallback in the run summary.

### Dispatch (foreground batches of 5)

Process the selected groups in **foreground** batches of up to 5 property-provers (these run fuzz harnesses — heavier than a static pass; **never** `run_in_background`). In one message spawn `min(5, remaining)` `property-prover` plugin agents (`subagent_type: "property-prover"`), **WAIT** for the whole batch, then spawn the next. On a rate-limit error, let the batch finish, report the limit hit, and **STOP**.

Prompt template per agent (the full verbatim group block):

```
Your target group is:

{{GROUP_BLOCK_FROM_TARGETS.MD}}

Property layer: {{PROPERTY_LAYER}}

The scope is {{SCOPE}}
```

Counterexamples the provers file are `status: suspected` issues under `.qa/issues/<severity>/` — they flow into Step 3 correlation and Steps 4–5 like any bug-finder issue. Do **not** dispatch poc-writers here; this step only discovers.

**VERIFY** (after the batches drain):

- [ ] Every selected group's property-prover returned.
- [ ] Any counterexample is filed as a `status: suspected` issue with a `poc:` pointing at the harness the prover wrote.
- [ ] For groups with no counterexample, the prover's returned summary records a **fuzzed-and-held** result (properties asserted, input ranges, iteration count) — a clean run is recorded, not silently dropped. This is a discovery aid, not a fail-closed gate: a prover that honestly reports "the framework cannot express property X" is acceptable and noted, not a STOP.

## Step 3: Complex Bug Correlation

This step looks **across** the individual findings produced in Step 2 to identify compound vulnerabilities — bugs whose severity is strictly higher than any single constituent issue because they combine multiple weaknesses into a chained attack, an eroded trust boundary, or a systemic architectural flaw. `explorer-complex` runs **once** (not in a loop); any new complex target groups it appends to `.qa/targets.md` are then handed to bug-finders using the same dispatch pattern as Step 2.

### Iteration

1. Spawn the registered `explorer-complex` plugin agent **exactly once** in foreground (`subagent_type: "explorer-complex"`). Its instructions are its system prompt — pass only per-run context. Use this prompt template:

```
The scope is {{SCOPE}}.
```

The agent's system prompt already specifies the input source (`.qa/issues/`), the required output format (target groups in `.qa/targets.md`), the severity-escalation bar, and the final-line contract.

The agent's final line is contractually one of:
- `No compound bugs found` — skip sub-steps 2–3; proceed to the VERIFY gate.
- `New complex target groups: <G>` — `<G>` new unchecked groups were appended to `.qa/targets.md`. Print this line to the user, then continue to sub-step 2.

2. If new complex groups were appended, dispatch the registered `bug-finder` plugin agent (`subagent_type: "bug-finder"`) for those new unchecked groups in `.qa/targets.md` using the **same rolling background pool as Step 2 sub-step 2** (≤15 in flight; spawn `min(15, remaining_unchecked_complex_groups)` to fill the window, then refill **one per completion** via `run_in_background: true`; drain the pool fully before the VERIFY; stop on rate-limit and **STOP**). The unit of work is a group block. Extract the full block (the `- [ ] Group: …` line plus its indented numbered items, preserving indentation) and use the same bug-finder prompt template as Step 2:

```
Your target group is:

{{GROUP_BLOCK_FROM_TARGETS.MD}}
```

   Identify "new" complex groups as the unchecked `- [ ] Group: …` lines that exist in `.qa/targets.md` *after* `explorer-complex` returned but were not there before (in practice: every `- [ ]` group line that is still unchecked at this point — Step 2's bug-finders flipped all prior groups to `- [x]` before this step began).

3. As **each** bug-finder returns (do not wait for the others), you **MUST**:
   a. Flip its group's checkbox from `- [ ]` to `- [x]` in `.qa/targets.md`, matching the line by its exact group label text (the part after `- [ ] `). Do not edit the indented numbered items underneath. If the group line cannot be found, create `.qa/tickets/human-<timestamp>.md` noting the mismatch and continue.
   b. Immediately spawn one replacement bug-finder for the next unchecked complex group (keeping ≤15 in flight), per the Concurrency contract. Repeat until no unchecked complex groups remain **and** the pool is fully drained.

4. Wait for every bug-finder spawned in this step to return before proceeding. Do **not** re-spawn `explorer-complex` — Step 3 runs it exactly once per qa-find-bugs invocation.

**VERIFY** (after this step):

- [ ] If `explorer-complex`'s final line was `New complex target groups: <G>`, then every newly appended `- [ ] Group: …` line in `.qa/targets.md` is now `- [x]`.
- [ ] If `explorer-complex`'s final line was `No compound bugs found`, `.qa/targets.md` is unchanged from the end of Step 2 (no new groups were appended).

## Step 4: POC Writing

**LOOP** — prove each suspected bug with a runnable test. Repeat the iteration below until the exit condition is met.

### Pre-loop A: ask the user which severities to process

You **MUST** ask the user which severity levels they want POCs for. Use the `AskUserQuestion` tool with these options:

- `critical + high`
- `critical + high + medium`
- `all (critical + high + medium + low)`

Store the answer as a comma-separated list `{{SEVERITIES}}` (e.g. `critical,high`, `critical,high,medium`, `critical,high,medium,low`). `critical` is always included alongside `high` — it is the most severe tier and must never be filtered out when high is processed. Suspected issues whose severity is not in `{{SEVERITIES}}` are **skipped entirely in this step** — they stay `suspected` and are surfaced in the Step 6 summary as "deferred".

### Pre-loop B: decide the test-layer mapping

You **MUST** read `.qa/knowledge/testing/index.md` and `.qa/knowledge/toolchain/index.md` and decide, once for the whole run, the environments the poc-writer uses. The poc-writer proves a bug with **two test types** — L1 (proof of existence) and L2 (proof of impact) — and L2 has a **primary** (highest-fidelity) environment plus an **optional integration fallback** for bugs that genuinely cannot be reproduced at the primary. Map each to a framework + test directory + run command. The decision is passed verbatim into every poc-writer and assessor spawn — subagents do not re-decide.

- **`{{L1_LAYER}}`** — the project's unit-test layer (most isolated, in-process). Pick the framework `.qa/knowledge/testing/index.md` lists with the most isolated setup (typically labeled "unit", or the framework that uses an in-memory mock environment).
- **`{{L2_LAYER}}`** — the **most production-faithful environment the project supports** for proving real impact through the real verification chain. Decide between two cases and **state in the value which one it is**, because that decides whether a live runtime comes up:
  - **Live runtime available** — if `.qa/knowledge/testing/index.md` documents an end-to-end / external-driver framework AND `.qa/knowledge/toolchain/index.md` does **not** list `.qa/scripts/run.sh` as `N/A`: set `{{L2_LAYER}}` to that external-driver layer (the framework for talking to a separately-running instance through its external interface — HTTP/RPC/CLI/SDK/on-the-wire client). This is the preferred L2.
    - **This test is mechanical — when both clauses hold, `{{L2_LAYER}}` IS the live-runtime driver, full stop.** You **MUST NOT** downgrade it to the in-process layer because you predict the findings will be hard or impossible to reproduce through the external interface (migrations / `on_runtime_upgrade`, genesis/storage states, deferred scheduling, upgrade-only code paths, etc.), nor because bringing the runtime up is slow or might fail its healthcheck. That per-finding "can't reproduce at L2" judgment belongs to the **poc-writer** — made one finding at a time and **documented**, by dropping to `{{L2_FALLBACK_LAYER}}` (below). It is **never** a blanket up-front decision by the orchestrator that zeroes the live layer out for every finding. If runtime bring-up genuinely cannot proceed, that is the Pre-loop C ticket/STOP path — **not** a reason to relabel the mapping to in-process.
  - **In-process only** — otherwise: set `{{L2_LAYER}}` to the project's in-process integration layer — the framework that wires the buggy module up with its real callers and validation (no mocked safeguards). May be the same framework as L1 if the project does not separate them; if so, say so explicitly in the value.
- **`{{L2_FALLBACK_LAYER}}`** — the project's in-process **integration** layer (real callers + validation, no mocked safeguards), offered as the lower-fidelity fallback for L2. Set it to that integration framework **only when `{{L2_LAYER}}` is a live-runtime layer and a distinct in-process integration layer exists** — and in that case it **MUST** be that layer, **never** `none`, so every poc-writer has a documented place to drop to for the findings whose state the external interface genuinely cannot set up. Otherwise — when `{{L2_LAYER}}` is already the in-process integration layer, or the project has no separate integration layer — set `{{L2_FALLBACK_LAYER}}` to the literal string `none — L2 has no lower-fidelity fallback on this project`. The poc-writer may only use this fallback after documenting that the bug is impossible to reproduce at `{{L2_LAYER}}`.

If the knowledge files are missing or skeletal, create `.qa/tickets/human-<timestamp>.md` and **STOP** — qa-onboarding is the upstream skill that produces them and the run cannot continue without a defensible mapping.

### Pre-loop C: bring up infrastructure (if the primary L2 uses a live runtime)

If `{{L2_LAYER}}` is the in-process integration layer (no live-runtime driver), set `{{INFRA_STATUS}}` to `"no live runtime — L2 runs in-process on this project"` and skip the rest of this sub-step.

**Skip on that ground alone.** A live `{{L2_LAYER}}` is brought up here **even when** its build is slow (a 20–40 min cold build is normal) or you suspect the healthcheck may fail. Build cost is **never** a reason to skip, and a healthcheck failure is decided by step 3's script below (→ infra ticket + STOP), **not** predicted in advance to avoid the work. A user instruction to "not stop" / "finish the workflow" means run this real path to completion — it is **not** license to route around the production-faithful layer.

Otherwise:

1. If `.qa/scripts/infra-start.sh` exists and is `OK` in toolchain knowledge (skip if `N/A`), run it from the project root.
2. Run `.qa/scripts/run.sh` from the project root. The script is idempotent — if a runtime is already up it will say so and exit 0.
3. Run `.qa/scripts/healthcheck.sh`. If it fails (non-zero exit, or the script's own retries time out), create `.qa/tickets/human-infra-<timestamp>.md` with the script output and **STOP** the workflow. Do **not** dispatch poc-writers against an unhealthy runtime.
4. Set `{{INFRA_STATUS}}` to a short string like `"live runtime RUNNING via .qa/scripts/run.sh — endpoint: <url from healthcheck output>; healthcheck OK"`.

The runtime stays up through Step 4 and Step 5. The orchestrator stops it after Step 5 (see "Post-loop infrastructure shutdown" below).

### Pre-loop D: how to classify an issue as runtime-exclusive

Exclusivity protects exactly **one** resource: the single shared **live** runtime instance. Most poc-writers are safe to run in parallel: L1 tests run in-process with isolated mock state, and live-runtime L2 tests are kept from colliding by the unique-ID isolation directive. Crucially, **any test that runs in-process (`cargo test` — L1, an in-process L2, or the L2-fallback) executes in its own OS process with its own `TestExternalities` genesis, shares nothing, and is always parallel-safe** — even when it performs a migration, `on_runtime_upgrade`, multi-day clock advance, mass-prune, or global-param change *inside that isolated harness*. So a bug being "a migration bug" or "a global-param bug" does **not** make it exclusive. Only a proof that **globally mutates the shared live runtime** is exclusive — two such tests (or one of them and any other live-runtime test) corrupt each other and must run **alone**.

Classify a suspected issue as **runtime-exclusive** only when its proof will both (a) run against the shared **live** runtime and (b) globally mutate it — i.e. a global mutation the live node *will* apply and every caller observes:

- **chain control** that affects everyone: halt/pause/emergency-stop, restart, fork, re-org, finalization or block-production control;
- a **global parameter or governance/sudo change**, or a pallet enable/disable, that alters shared runtime config for all callers **and is applied against the live node**;
- an **unsigned / global write** (e.g. a drand pulse) committed to the live runtime that siblings would read back.

**Do NOT classify these as exclusive — they are parallel-safe:** any bug whose repro requires a **migration / `on_runtime_upgrade` / storage-version or spec-version bump / controlled genesis / advancing time by epochs or days / mass storage prune**. A running Aura node cannot be upgraded or fast-forwarded, so these *physically cannot run on the live node* — the poc-writer is forced into the isolated in-process L2-fallback (own process, own genesis), which shares nothing. The very signals that look "global" here are what guarantee the test never touches the shared runtime.

To classify, read the issue's `feature` label, `file:` paths, and "Code Path"/body. **Honor an explicit hint**: if the issue frontmatter carries `runtime_exclusive: true` (set by a bug-finder, or by a prior poc-writer that hit this wall), treat it as exclusive regardless.

Two rules:

- **This classification only applies when a live runtime is up.** If `{{L2_LAYER}}` runs in-process (`{{INFRA_STATUS}}` says no live runtime), there is no shared runtime — every issue is parallel-safe and the exclusive lane stays empty.
- **When unsure, default to shared — the poc-writer is the authority, not your up-front guess.** The orchestrator cannot reliably predict which layer a bug lands on; many "global"-looking bugs drop to the in-process fallback and never touch the live node. The fail-safe makes optimistic parallelism cheap: a shared-mode poc-writer is **forbidden** from globally mutating the live runtime, so if its proof genuinely needs that it sets `runtime_exclusive: true`, leaves the issue `suspected`, and stops **before** mutating — re-queuing itself to the exclusive lane. A misclassification therefore costs one wasted attempt, never a corrupted sibling. Reserve the exclusive pre-seed for the unambiguous live-mutating signals above (especially chain control) and for `runtime_exclusive: true` hints.

### Iteration

Process suspected issues with **two lanes**, all poc-writers running in the **foreground** (never `run_in_background`), with a concurrency budget of **5**:

- **Shared lane** — parallel-safe issues, run as **foreground** batches of up to 5, refilled each time a batch returns. (Unlike Step 2's bug-finders, poc-writers stay foreground — they are batch-and-WAIT, not a rolling background pool.)
- **Exclusive lane** — runtime-exclusive issues, run strictly **one at a time and alone** (no other poc-writer of either lane in flight), after the shared lane has fully drained.

**Concurrency contract** (you **MUST** uphold every rule):

- **INVARIANT** — at most 5 poc-writers concurrent; a runtime-exclusive poc-writer runs **alone** (it is the only poc-writer in flight while it runs).
- **All poc-writers run in the FOREGROUND** — never pass `run_in_background: true`.
- **ON each entry and after every batch returns** — re-run `scripts/query-issues.sh suspected {{SEVERITIES}}` (the set changes as agents move/relabel files), then classify each path (Pre-loop D) and **immediately spawn the next batch** to refill the lane the moment the current batch returns. Never let the lane sit idle while suspected issues of a selected severity remain:
  - If **shared** issues remain unspawned → in a single message spawn a batch of `min(5, shared_remaining)` shared poc-writers (`Execution mode: shared`), then **WAIT** for the whole batch to return before re-querying.
  - Else, if **no shared** issues remain unspawned and **exclusive** issues remain → spawn exactly **one** exclusive poc-writer (`Execution mode: exclusive`) in the foreground, **WAIT** for it to return, then re-query. Do not spawn anything alongside it.
  - Repeat this query-then-refill cycle until `scripts/query-issues.sh suspected {{SEVERITIES}}` is empty and no poc-writer is in flight (the **LOOP EXIT** below).
- **ON rate-limit error from a spawn** — stop spawning new agents, let the current batch finish, report the limit hit, and **STOP**.

Use this prompt template for each agent (fill `Execution mode` with the lane that dispatched it):

```
The issue is {{ISSUE_PATH_FROM_QUERY}}

Test-layer mapping for this project (decided by orchestrator — use these exactly, do not re-derive):
- L1: {{L1_LAYER}}
- L2: {{L2_LAYER}}
- L2 fallback: {{L2_FALLBACK_LAYER}}

Infrastructure: {{INFRA_STATUS}}
Execution mode: {{EXEC_MODE}}

Do NOT call .qa/scripts/run.sh, .qa/scripts/stop.sh, .qa/scripts/infra-start.sh, or .qa/scripts/infra-stop.sh — the orchestrator owns infrastructure lifecycle. If the runtime appears unhealthy during your test, create a human ticket and stop.

For test isolation (parallel poc-writers may share the same live runtime): use unique IDs derived from the current nanosecond timestamp or this issue's filename for any account, key, namespace, tenant, or other identifier your test creates. Do not hardcode IDs that could collide with a sibling poc-writer's test.
```

Where `{{EXEC_MODE}}` is one of:

- `shared` — siblings may be running against the same live runtime. Use unique IDs for any live-runtime entity your test creates. You **may** freely run a migration, `on_runtime_upgrade`, time-advance, mass-prune, or global-param change **inside an isolated in-process harness** (`cargo test` — the L2-fallback or any in-process layer), because that process shares nothing. You **must not** perform a global mutation against the **shared live runtime** (an upgrade/migration/global-param/governance/halt/restart/shared-clock advance applied to the running node). If your proof genuinely needs that, set `runtime_exclusive: true`, leave the issue `suspected`, and stop — the next query routes it to the exclusive lane.
- `exclusive` — you are the only poc-writer in flight; a global mutation of the **live** runtime is permitted because no sibling can be corrupted.

The poc-writer may move the issue file between severity subdirs (e.g. to `invalid/` if can't-reproduce, or to a different severity dir if it corrected the severity) — that is expected. A `shared`-mode poc-writer that discovers its bug genuinely needs a global mutation **of the live runtime** (not one it can stage inside an isolated in-process harness) sets `runtime_exclusive: true` on the issue and leaves it `suspected`; the next query re-classifies it into the exclusive lane.

**LOOP EXIT:** `scripts/query-issues.sh suspected {{SEVERITIES}}` returns empty output **and** no poc-writer is in flight.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh suspected {{SEVERITIES}}` is empty — no issue of a selected severity has `status: suspected`.
- [ ] Every issue in `{{SEVERITIES}}` that was suspected now has `status: reproduced` (still in its severity subdir) or `status: can't-reproduce` (moved under `.qa/issues/invalid/`).
- [ ] For every issue with `status: reproduced`, the `poc:` field **MUST** point to a test file in the **project's codebase** (not under `.qa/`) and the POC section **MUST** show `Test status: GREEN (passing)`.

## Step 5: Assessment

**LOOP** — skeptically assess each reproduced bug through an adversarial debate. Repeat the iteration below until the exit condition is met.

Each reproduced bug is assessed by a **three-agent debate that you, the orchestrator, drive** — because spawning subagents requires the spawn tool, and **a subagent cannot spawn subagents**, so the agents themselves cannot run the debate. All three agents run in the **foreground** (never `run_in_background`). Per issue:

1. spawn `assessment-skeptic` (argues the bug is wrong / overrated) **and** `assessment-advocate` (argues it is real / underrated) **in parallel** — both independently re-run the PoC and write an evidence-tagged report to `.qa/tmp/assessment/`;
2. when **both** reports exist, spawn the `assessor` (the arbiter) with **both report paths** — it weighs the evidence, spot-checks the decisive contested claims, and writes the verdict into the issue file. The assessor does **not** spawn anything.

### Iteration

Process reproduced issues in **foreground batches of up to 3 issues**. Within a batch, every issue runs both debate stages together: first all the adversary pairs in parallel, then all the arbiters in parallel. All agents run in the **foreground** (never `run_in_background`). The hard ceiling per batch is therefore ≤ 6 adversaries (the debate phase) then ≤ 3 assessors (the arbiter phase); never exceed 3 issues per batch.

1. You **MUST** run `scripts/query-issues.sh reproduced {{SEVERITIES}}` from the project root (reusing `{{SEVERITIES}}` from Step 4). Each line of stdout is a `status: reproduced` issue path. If the output is empty → **LOOP EXIT**.
2. **Concurrency contract** (uphold every rule):
   - **INVARIANT** — at most 3 issues per batch; the debate phase runs all of a batch's adversaries in the foreground, the arbiter phase runs all of a batch's assessors in the foreground.
   - **All agents run in the FOREGROUND** — never pass `run_in_background: true`.
   - **Debate phase** — take up to 3 reproduced issues as a batch. In a single message spawn the `assessment-skeptic` and `assessment-advocate` plugin agents (`subagent_type` exactly those; **never** a generic type like `Explore` — it silently runs a weaker model and guts the debate) for **every issue in the batch** — up to 6 agents in the one message — using the **adversary prompt** below, then **WAIT** for all of them. Derive each issue's report paths from its stem (the filename without `.md`):
     - skeptic → `.qa/tmp/assessment/<issue-stem>.skeptic.md`
     - advocate → `.qa/tmp/assessment/<issue-stem>.advocate.md`
   - **Arbiter phase** — once the debate phase returns, for each issue confirm both report files exist, then in a single message spawn the `assessor` plugin agent (`subagent_type: "assessor"`) for **every issue in the batch** using the **arbiter prompt** below, passing both report paths, and **WAIT** for all of them. If one adversary died without writing its report, re-spawn that one once; if it fails again, spawn the assessor anyway and tell it the other report is missing.
   - **ON the batch completing** (all assessors returned) — re-run the query (sub-step 1) and process the next batch.
   - **ON rate-limit error from a spawn** — stop spawning new agents, let the current phase finish, report the limit hit, and **STOP**.

**Adversary prompt** (skeptic and advocate — identical except the report path):

```
The issue is {{ISSUE_PATH_FROM_QUERY}}
Write your report to {{ROLE_REPORT_PATH}}

Scope: {{SCOPE}}

Test-layer mapping for this project (decided by orchestrator — source of truth for poc-level; do not re-derive):
- L1: {{L1_LAYER}}
- L2: {{L2_LAYER}}
- L2 fallback: {{L2_FALLBACK_LAYER}}

Infrastructure: {{INFRA_STATUS}}

Do NOT call .qa/scripts/run.sh, .qa/scripts/stop.sh, .qa/scripts/infra-start.sh, or .qa/scripts/infra-stop.sh — the orchestrator owns infrastructure lifecycle. The runtime above is already up; reuse it for any test re-run. If the runtime appears unhealthy, create a human ticket and stop.

For test isolation (your sibling adversary and other issues' debates share this runtime): derive every ID your re-runs create from this issue's filename + your role name + the nanosecond clock.
```

**Arbiter prompt** (the `assessor`, spawned only after both reports exist):

```
The issue is {{ISSUE_PATH_FROM_QUERY}}

Adversary reports (read BOTH):
- skeptic: .qa/tmp/assessment/{{ISSUE_STEM}}.skeptic.md
- advocate: .qa/tmp/assessment/{{ISSUE_STEM}}.advocate.md

Scope: {{SCOPE}}

Test-layer mapping for this project (decided by orchestrator — source of truth when validating the poc-writer's level claim):
- L1: {{L1_LAYER}}
- L2: {{L2_LAYER}}
- L2 fallback: {{L2_FALLBACK_LAYER}}

Infrastructure: {{INFRA_STATUS}}

Do NOT call .qa/scripts/run.sh, .qa/scripts/stop.sh, .qa/scripts/infra-start.sh, or .qa/scripts/infra-stop.sh — the orchestrator owns infrastructure lifecycle. The runtime above is already up; reuse it for any spot-check re-run. If the runtime appears unhealthy, create a human ticket and stop.

For test isolation (other issues' debates may share this runtime): derive every ID your spot-check re-runs create from this issue's filename + the nanosecond clock.
```

Where `{{ROLE_REPORT_PATH}}` is the skeptic/advocate path above and `{{ISSUE_STEM}}` is the issue filename without `.md`.

**LOOP EXIT:** `scripts/query-issues.sh reproduced {{SEVERITIES}}` returns empty output (checked between batches, when nothing is in flight).

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh reproduced {{SEVERITIES}}` is empty — no issue of a selected severity has `status: reproduced`.
- [ ] Every issue of a selected severity that was reproduced now has `status: known`, `status: confirmed`, `status: challenged`, or `status: out-of-scope`.

### Post-loop infrastructure shutdown

After the Step 5 LOOP EXIT (and before Step 6), if you started infrastructure in the Step 4 pre-loop:

1. Run `.qa/scripts/stop.sh` from the project root.
2. If you ran `.qa/scripts/infra-start.sh` during pre-loop, run `.qa/scripts/infra-stop.sh`.
3. If either stop command fails, surface the failure in the Step 6 report (do not block the report — the runtime is already de-prioritized at this point).

Skip this entirely if `{{INFRA_STATUS}}` was the no-live-runtime value.

## Step 6: Verify and Report

This step has two phases: **VERIFY** completeness across all issues, then **REPORT** the summary on success. The verification gate fails closed — if any condition is unmet, **STOP** without reporting.

### Phase A — Verify

1. You **MUST** run `scripts/query-issues.sh --counts` and record the summary.
2. You **MUST** run `scripts/query-issues.sh suspected` and `scripts/query-issues.sh reproduced`.
3. You **MUST** run `scripts/query-issues.sh confirmed` and, for each returned path, read the file to check the `poc:` field.
4. **Lost-finding reconciliation.** A multi-session run on a repo that is `git pull`/`checkout`-updated between sessions can drop an already-`confirmed`/`known` issue file while its `@qa-review: issue` annotations (and `.qa/targets.md` references) survive — a confirmed finding silently evaporates from the deliverable. Detect orphans:
   - Collect every `bug-<unix-ms>-<slug>` id recorded as `status: confirmed` or `status: known` anywhere the run persisted it: `grep -rhoE "bug-[0-9]{13}-[a-z0-9-]+\.md \| .* status: (confirmed|known)" {{SCOPE}} .qa/targets.md .qa/annotations-snapshots/ 2>/dev/null`, take the unique ids.
   - For **each** such id, verify a live issue file exists (`.qa/issues/**/<id>.md`) **or** the id is represented in the current report (a re-filed successor covering the same finding, or an explicit disposition).
   - Any id that is recorded `confirmed`/`known` but has **no live file and no successor** is a **lost finding**. It requires an explicit disposition before the run may report: `superseded-by <commit/PR/issue>` (the underlying code changed and the finding no longer applies — e.g. an upstream fix) or `still-open` (re-file it). Record the disposition in `.qa/tickets/human-<timestamp>.md`.

**VERIFY**:

- [ ] `scripts/query-issues.sh suspected` output is empty. `suspected` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] `scripts/query-issues.sh reproduced` output is empty. `reproduced` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] Allowed final statuses are exactly: `can't-reproduce`, `known`, `confirmed`, `challenged`, `out-of-scope`. Any other status is an error.
- [ ] Every issue with `status: confirmed` has a non-empty `poc:` field pointing to a test file in the project's codebase.
- [ ] **No orphaned confirmed/known finding.** Every id from step 4 has a live issue file, a report successor, or a written `superseded-by`/`still-open` disposition. An undispositioned orphan **STOPS** the run — report the id(s) and the annotations that reference them.
- [ ] **Critical-hypothesis gate still closed (fail-closed, re-checked here).** Re-run `grep -rnE "@qa-review: *reviewed.*\[crit-hypothesis: discharged\]" {{SCOPE}}` — it **MUST** be empty. The Step-2.5 gate is re-verified at the end of the run because the annotated source is about to be snapshotted (Step 6.5): a lingering `discharged` tag would ship a non-terminal "safe" verdict in the deliverable. If any hit remains, run its Step-2.5 recheck now (or, if a session boundary lost the context, create `.qa/tickets/human-<timestamp>.md`) and **STOP** — do not snapshot or report a `discharged` tag.
- [ ] If any condition above fails, report the specific issue file(s) and **STOP** — do not proceed to Phase B.

### Phase B — Report

Only enter this phase if every VERIFY condition above passed. You **MUST** tell the user:

- **Coverage**: how many targets reviewed, how many source files annotated.
- **Issues found**: total count (from `scripts/query-issues.sh --counts`).
- **Breakdown by final status**:
  - `confirmed` — real, verified bugs reaching in-scope behavior (list each with severity, likelihood, title, file, and POC link)
  - `known` — real but already known issues (documented, audit-reported, or already fixed)
  - `challenged` — rejected findings with brief reason
  - `out-of-scope` — real bugs whose buggy code and effect both lie outside the user-specified scope (list informationally; severity reflects real impact)
  - `can't-reproduce` — could not be proven with POC
- **Validation level — flag every finding that skipped the Step-5 debate.** A finding whose severity fell outside `{{SEVERITIES}}` (e.g. a `low` when only `critical,high,medium` were processed), or that a single poc-writer down-rated without the skeptic/advocate/assessor pass, is **not adversarially assessed**. List such findings under an explicit **"reproduced — single-reviewer, not adversarially assessed"** heading, separate from `confirmed`. Never present an un-debated finding as a peer of a confirmed one (no implied likelihood it didn't earn) — the reader must be able to tell, at a glance, which findings carry arbiter sign-off and which carry one reviewer's word.
- **Human tickets**: any tickets in `.qa/tickets/human-*.md` needing attention.
- **Knowledge updates**: which tech-writer tickets were processed, which (if any) remain open.
- **Warnings**: **read `.qa/tmp/run-warnings.md` (if it exists) and surface every line in it verbatim** — these are persisted across sessions precisely so a resumed run still reports them (a warning may **never** be downgraded to "computed in a prior session, cannot re-tally"). Add any uncovered targets from Step 2, the Step-2 reasoning-marker total and any zero-marker reviewed-file warnings, and any other warnings accumulated during the run.

## Step 6.5: Snapshot annotated files

After the Phase B report, write a snapshot of every file in scope that contains a `@qa-review:` annotation. This baseline is read by `qa-migrate-annotations` to reconcile annotations after a future `git checkout` / `git pull` / `git rebase` / `git merge`. Each run **appends a new snapshot** under `.qa/annotations-snapshots/<id>/` — prior snapshots are never overwritten, so the store keeps a per-run history that migration can pick from.

Invoke the shared snapshot script from the sibling `migrate-annotations` skill:

```bash
../migrate-annotations/scripts/snapshot.sh "<SCOPE>"
```

Where `<SCOPE>` is the user-supplied scope from Step 1 (e.g. `src/`, `.`). Resolve the path correctly when this skill is plugin-installed — the sibling `migrate-annotations` skill lives at the same relative position regardless of install path.

If the script errors (missing scope path, permission issue, etc.), surface the error to the user as a one-line **Warning** under the Phase B report. Do not abort the run — at this point the find-bugs work is already complete; a missing snapshot just means a future `qa-migrate-annotations` invocation will be a no-op until find-bugs is re-run.

The snapshot writer appends a new `.qa/annotations-snapshots/<id>/` each run, so re-running find-bugs adds a fresh baseline of the current annotated state without discarding earlier ones.

**Also persist the issue files into the same snapshot.** Annotations are snapshotted because a tree-changing git operation clobbers them; the issue files under `.qa/issues/` are equally at risk when sessions span repo updates, yet the snapshot above captures only source. After the snapshot script returns, copy the current issues into that run's snapshot dir so confirmed findings survive a future reset and the Phase-A reconciliation gate has a source of truth to diff against:

```bash
SNAP=$(ls -dt .qa/annotations-snapshots/*/ | head -1)   # the snapshot just written
mkdir -p "$SNAP/issues" && cp -R .qa/issues/. "$SNAP/issues/"
```

If the copy fails, surface it as a one-line **Warning** under the Phase B report — do not abort (the run's findings are already in `.qa/issues/`; this only affects future-session recovery).
