---
name: qa-find-bugs
description: "Find bugs in a software project through deep code review, then prove them with POC tests and skeptically verify them. Supports specializations for Solidity smart contracts, Solana programs, Sui Move modules, and generic codebases. Use this skill when the user wants to find bugs, do a security review, audit code, hunt for vulnerabilities, or review a codebase for correctness issues. Requires qa-explore to have been run first."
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
    bug_finders    [shape=box     label="Spawn bug-finders for unchecked\ngroups (1–3 targets each) —\nPARALLEL sliding window, max 10,\nreplenish 1-for-1"];
    mark_done      [shape=box     label="As each returns:\nflip group's - [ ] -> - [x]\nin .qa/targets.md"];
    drained        [shape=diamond label="All bug-finders\nthis iteration done?"];
    verify2        [shape=box     label="VERIFY (Step 2):\nno uncovered targets,\n@qa-review annotations present"];

    correlator     [shape=box     label="Step 3: spawn explorer-complex\nonce (foreground) — same\nprompt-pointer pattern as other agents"];
    corr_result    [shape=diamond label="correlator final line?"];
    corr_finders   [shape=box     label="Spawn bug-finders for new\ncomplex groups in .qa/targets.md —\nPARALLEL sliding window, max 10,\nreplenish 1-for-1"];
    corr_mark      [shape=box     label="As each returns:\nflip group's - [ ] -> - [x]\nin .qa/targets.md"];
    corr_drained   [shape=diamond label="All bug-finders\nfor complex groups done?"];
    verify3        [shape=box     label="VERIFY (Step 3):\nall newly appended complex groups\nare - [x] in .qa/targets.md"];

    ask_sev        [shape=box     label="AskUserQuestion: which severities?\nhigh / high+medium / all\n=> {{SEVERITIES}}"];
    decide_layers  [shape=box     label="Step 4 pre-loop B: decide\nL1/L2/L3 layer mapping from\n.qa/knowledge/{testing,toolchain}/"];
    start_infra    [shape=box     label="Step 4 pre-loop C:\nrun.sh + healthcheck\n(skip if L3 collapses to L2)"];
    infra_ok       [shape=diamond label="healthcheck OK?"];
    stop_infra_fail [shape=box style=filled fillcolor=lightcoral label="Create infra ticket, STOP"];

    poc_query      [shape=box     label="Step 4 (LOOP): run\nquery-issues.sh suspected {{SEVERITIES}}"];
    poc_empty      [shape=diamond label="output empty?"];
    poc_writers    [shape=box     label="Spawn up to 3 poc-writers\nPARALLEL (batch=3),\nwith mapping + infra status,\nwait for batch (may move issue files)"];
    verify4        [shape=box     label="VERIFY (Step 4):\nno suspected; reproduced have\ngreen POC in project tests"];

    inv_query      [shape=box     label="Step 5 (LOOP): run\nquery-issues.sh reproduced {{SEVERITIES}}"];
    inv_empty      [shape=diamond label="output empty?"];
    investigators  [shape=box     label="Spawn one investigator per path,\nPARALLEL, with mapping + infra status,\nwait for all"];
    verify5        [shape=box     label="VERIFY (Step 5):\nno reproduced; all\nknown/confirmed/challenged/out-of-scope"];
    stop_infra     [shape=box     label="Post-Step-5: stop.sh\n(skip if no infra was started)"];

    final          [shape=box     label="Step 6 (VERIFY): run --counts,\nquery suspected & reproduced (must be empty),\nread confirmed for poc:"];
    final_ok       [shape=diamond label="All VERIFY conditions pass?"];
    stop_final     [shape=box style=filled fillcolor=lightcoral label="Report failing issue files, STOP"];

    summary        [shape=box style=filled fillcolor=lightgreen label="Step 6 (REPORT): summary\n(coverage, issues, tickets, warnings)"];

    start -> preflight -> pf_ok;
    pf_ok -> stop_pf  [label="no"];
    pf_ok -> explorer [label="yes"];

    explorer -> expl_result;
    expl_result -> verify2 [label="No new targets\n(LOOP EXIT)"];
    expl_result -> bug_finders [label="New target groups: <G> (<T> targets)"];
    bug_finders -> mark_done -> drained;
    drained -> bug_finders [label="no — replenish window"];
    drained -> explorer [label="yes — re-run explorer"];

    verify2 -> correlator -> corr_result;
    corr_result -> verify3 [label="No compound bugs found"];
    corr_result -> corr_finders [label="New complex target groups: <G>"];
    corr_finders -> corr_mark -> corr_drained;
    corr_drained -> corr_finders [label="no — replenish window"];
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
    inv_empty -> investigators [label="no"];
    investigators -> inv_query [label="re-query"];

    verify5 -> stop_infra -> final -> final_ok;
    final_ok -> stop_final [label="no"];
    final_ok -> summary [label="yes"];
}
```

Copy this checklist and track your progress:

```
- [ ] Step 1: Preflight
- [ ] Step 2: Discover and Find Bugs
- [ ] Step 3: Complex Bug Correlation
- [ ] Step 4: POC Writing
- [ ] Step 5: Investigation
- [ ] Step 6: Verify and Report
```

## Keywords

Keyword definitions (MUST, MUST NOT, SHOULD, MAY, STOP, LOOP, LOOP EXIT, VERIFY, PARALLEL) live in `references/keywords.md`. Read that file once at the start of the run; obey them literally throughout.

## Invoke variables

These session variables are referenced throughout the workflow. Resolve them once and reuse.

- **`{{SCOPE}}`** — set in Step 1. One of:
  - a single path validated against the project root (e.g. `/backend/src`),
  - a comma-separated list of paths (files or directories — e.g. `/contracts/Vault.sol,/contracts/Router.sol,/contracts/curves/`),
  - the literal string `the whole project`.

  `{{SCOPE}}` is the *only* source of truth for what the user wants reviewed. Project-level scope documents are informational context — they do not override `{{SCOPE}}` and they are not a filter that suppresses bug reports.
- **`{{SEVERITIES}}`** — set in Step 4 via `AskUserQuestion`. Comma-separated list of severities to process (`high`, `high,medium`, or `high,medium,low`). Lifetime: Step 4 onward.
- **`{{L1_LAYER}}`**, **`{{L2_LAYER}}`**, **`{{L3_LAYER}}`** — set in the Step 4 pre-loop. Each is a one-paragraph description of the framework, test directory, and run command for that escalation level on this project, decided once from `.qa/knowledge/testing/` and `.qa/knowledge/toolchain/`. `{{L3_LAYER}}` may be `"L3 collapses to L2 — project documents no live-runtime driver"`. Lifetime: Step 4 and Step 5.
- **`{{INFRA_STATUS}}`** — set in the Step 4 pre-loop. Either `"live runtime RUNNING via .qa/scripts/run.sh — endpoint: <url>; healthcheck OK"` or `"no live runtime — L3 not applicable on this project"`. Lifetime: Step 4 and Step 5.
- **`{{GROUP_BLOCK_FROM_TARGETS.MD}}`** — per bug-finder spawn. The verbatim group block from `.qa/targets.md`: one `- [ ] Group: …` line plus its indented numbered items. Lifetime: one bug-finder invocation.
- **`{{ISSUE_PATH_FROM_QUERY}}`** — per poc-writer / investigator spawn. One line of `scripts/query-issues.sh` output (a path under `.qa/issues/`). Lifetime: one agent invocation.

## Orchestrator Rules

- You **MUST NOT** review code, modify source files, create issue files, or write POCs yourself. All of that is delegated to subagents.
- You **MUST** execute steps in numeric order. You **MUST NOT** skip a step unless the step itself says so (e.g., "SHOULD skip if the input is empty").
- You **MUST** wait for every spawned agent to complete before moving to the next step.
- You **MUST** surface any human tickets created during the run.
- You **own the infrastructure lifecycle for L3 tests.** When the project documents a live-runtime driver, you start it once in the Step 4 pre-loop, verify it with healthcheck, leave it up through Step 4 and Step 5 (both poc-writers and investigators may rerun L3 tests against it), and stop it after Step 5. Subagents **MUST NOT** call `.qa/scripts/run.sh`, `.qa/scripts/stop.sh`, `.qa/scripts/infra-start.sh`, or `.qa/scripts/infra-stop.sh` themselves.
- You **decide the L1/L2/L3 test-layer mapping once** from the project's knowledge files and pass it into every poc-writer and investigator spawn. Subagents **MUST NOT** re-derive the mapping from the knowledge files — the orchestrator's decision is authoritative for the run.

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

1. Spawn the single `explorer` agent with opus model in foreground with {{SCOPE}} if it was defined by user.

Use this prompt template:

```
Your instructions are in agents/explorer.md - read it.
The scope is {{SCOPE}}
```

The explorer's final line of output is contractually one of:
- `No new targets` — **LOOP EXIT**. End the workflow here and proceed to Step 6 (Verify and Report). Do not run bug-finders, correlation, POC writing, investigation, or any later step, because there is nothing new to process.
- `New target groups: <G> (<T> targets)` — `<G>` new groups (each containing 1–3 individual targets, total `<T>`) were appended to `.qa/targets.md`. Print this line to the user, then continue to sub-step 2.

2. Spawn bug-finder agents for **unchecked target groups** in `.qa/targets.md` using a **PARALLEL** sliding window. **The unit of work is a group, not an individual target.** A group is a top-level checkbox line of the form `- [ ] Group: <name> — …` followed by indented numbered items (1–3). Skip groups whose checkbox is already `- [x]` — those were completed in a prior iteration.

   **Concurrency contract** (you **MUST** uphold every rule below):
   - **INVARIANT** — `concurrent_agents ≤ 10` at every moment.
   - **ON initial dispatch** — in a single message, spawn `min(10, unchecked_groups)` bug-finders with `run_in_background: true`.
   - **ON agent return** — flip its group's `- [ ]` → `- [x]` (see step 3), then immediately spawn exactly one bug-finder for the next unchecked group, if any. Do **not** wait for the rest of the batch to drain.
   - **ON rate-limit error from a spawn** — stop spawning new agents, let in-flight ones finish, report the limit hit, and **STOP**.

   For each group, extract the **full block** from `.qa/targets.md`: the `- [ ] Group: …` line plus all of its indented numbered items, preserving their original indentation. Use this prompt template for each agent:

```
Your instructions are in agents/bug-finder.md - read it.
Your target group is:

{{GROUP_BLOCK_FROM_TARGETS.MD}}
```

   `{{GROUP_BLOCK_FROM_TARGETS.MD}}` is the verbatim group block — the `- [ ]` line and its indented numbered items.

3. As each bug-finder finishes, you **MUST**, in this order:
   a. Immediately mark its group as done in `.qa/targets.md` by flipping the group's checkbox from `- [ ]` to `- [x]` on the matching `Group: <name>` line. Match the line by its exact group label text (the part after `- [ ] `, e.g. `Group: collateral lifecycle — …`). Do **not** edit the indented numbered items underneath — only the group's checkbox flips. If the group line cannot be found, create `.qa/tickets/human-<timestamp>.md` noting the mismatch and continue.
   b. If unchecked groups remain, spawn exactly one new bug-finder for the next unchecked group to keep the window full (up to 10 concurrent).

4. Once every bug-finder spawned in this iteration has returned (and every corresponding group line in `.qa/targets.md` is `- [x]`), return to step 1 and spawn the explorer again to re-discover more targets.

**LOOP EXIT:** no uncovered groups under the scope.

**VERIFY** (after the loop exits):

- [ ] There are no uncovered targets under the scope (every `- [ ] Group: …` line in `.qa/targets.md` is now `- [x]`).

## Step 3: Complex Bug Correlation

This step looks **across** the individual findings produced in Step 2 to identify compound vulnerabilities — bugs whose severity is strictly higher than any single constituent issue because they combine multiple weaknesses into a chained attack, an eroded trust boundary, or a systemic architectural flaw. `explorer-complex` runs **once** (not in a loop); any new complex target groups it appends to `.qa/targets.md` are then handed to bug-finders using the same dispatch pattern as Step 2.

### Iteration

1. Spawn the `explorer-complex` agent **exactly once** in foreground, using the same prompt-pointer pattern as the other agents in this workflow. Use this prompt template:

```
Your instructions are in agents/explorer-complex.md - read it.
The scope is {{SCOPE}}.
```

The agent reads its full instructions from `agents/explorer-complex.md`, which already specifies the input source (`.qa/issues/`), the required output format (target groups in `.qa/targets.md`), the severity-escalation bar, and the final-line contract.

The agent's final line is contractually one of:
- `No compound bugs found` — skip sub-steps 2–3; proceed to the VERIFY gate.
- `New complex target groups: <G>` — `<G>` new unchecked groups were appended to `.qa/targets.md`. Print this line to the user, then continue to sub-step 2.

2. If new complex groups were appended, dispatch **bug-finder** agents for those new unchecked groups in `.qa/targets.md` using the **same PARALLEL sliding-window pattern as Step 2 sub-step 2** (initial dispatch of `min(10, new_unchecked_complex_groups)` with `run_in_background: true`; **INVARIANT** `concurrent_agents ≤ 10`; replenish 1-for-1 as each returns; stop on rate-limit and **STOP**). The unit of work is a group block. Extract the full block (the `- [ ] Group: …` line plus its indented numbered items, preserving indentation) and use the same bug-finder prompt template as Step 2:

```
Your instructions are in agents/bug-finder.md - read it.
Your target group is:

{{GROUP_BLOCK_FROM_TARGETS.MD}}
```

   Identify "new" complex groups as the unchecked `- [ ] Group: …` lines that exist in `.qa/targets.md` *after* `explorer-complex` returned but were not there before (in practice: every `- [ ]` group line that is still unchecked at this point — Step 2's bug-finders flipped all prior groups to `- [x]` before this step began).

3. As each bug-finder finishes, you **MUST**, in this order:
   a. Immediately flip its group's checkbox from `- [ ]` to `- [x]` in `.qa/targets.md`, matching the line by its exact group label text (the part after `- [ ] `). Do not edit the indented numbered items underneath. If the group line cannot be found, create `.qa/tickets/human-<timestamp>.md` noting the mismatch and continue.
   b. If unchecked complex groups remain, spawn exactly one new bug-finder for the next unchecked complex group to keep the window full (up to 10 concurrent).

4. Wait for every bug-finder spawned in this step to return before proceeding. Do **not** re-spawn `explorer-complex` — Step 3 runs it exactly once per qa-find-bugs invocation.

**VERIFY** (after this step):

- [ ] If `explorer-complex`'s final line was `New complex target groups: <G>`, then every newly appended `- [ ] Group: …` line in `.qa/targets.md` is now `- [x]`.
- [ ] If `explorer-complex`'s final line was `No compound bugs found`, `.qa/targets.md` is unchanged from the end of Step 2 (no new groups were appended).

## Step 4: POC Writing

**LOOP** — prove each suspected bug with a runnable test. Repeat the iteration below until the exit condition is met.

### Pre-loop A: ask the user which severities to process

You **MUST** ask the user which severity levels they want POCs for. Use the `AskUserQuestion` tool with these options:

- `high` only
- `high + medium`
- `all (high + medium + low)`

Store the answer as a comma-separated list `{{SEVERITIES}}` (e.g. `high`, `high,medium`, `high,medium,low`). Suspected issues whose severity is not in `{{SEVERITIES}}` are **skipped entirely in this step** — they stay `suspected` and are surfaced in the Step 6 summary as "deferred".

### Pre-loop B: decide the L1/L2/L3 test-layer mapping

You **MUST** read `.qa/knowledge/testing/index.md` and `.qa/knowledge/toolchain/index.md` and decide, once for the whole run, what L1, L2, and L3 mean on this project. The decision is then passed verbatim into every poc-writer and investigator spawn — subagents do not re-decide.

Map each level to a framework + test directory + run command:

- **`{{L1_LAYER}}`** — the project's unit-test layer (most isolated, in-process). Pick the framework `.qa/knowledge/testing/index.md` lists with the most isolated setup (typically labeled "unit", or the framework that uses an in-memory mock environment).
- **`{{L2_LAYER}}`** — the project's integration layer (in-process, exercises the real verification chain). Pick the framework that wires the buggy module up with its real callers and validation. May be the same framework as L1 if the project does not separate them — if so, say so explicitly in the value.
- **`{{L3_LAYER}}`** — the project's end-to-end / external-driver layer that talks to a live runtime. Pick the framework documented for talking to a separately-running instance through its external interface (HTTP/RPC/CLI/SDK/on-the-wire client). **If `.qa/knowledge/toolchain/index.md` lists `.qa/scripts/run.sh` as `N/A` OR `.qa/knowledge/testing/index.md` documents no external-driver framework, set `{{L3_LAYER}}` to the literal string `L3 collapses to L2 — project documents no live-runtime driver`.**

If the knowledge files are missing or skeletal, create `.qa/tickets/human-<timestamp>.md` and **STOP** — qa-onboarding is the upstream skill that produces them and the run cannot continue without a defensible mapping.

### Pre-loop C: bring up infrastructure (if L3 uses live runtime)

If `{{L3_LAYER}}` is the collapsed value, set `{{INFRA_STATUS}}` to `"no live runtime — L3 not applicable on this project"` and skip the rest of this sub-step.

Otherwise:

1. If `.qa/scripts/infra-start.sh` exists and is `OK` in toolchain knowledge (skip if `N/A`), run it from the project root.
2. Run `.qa/scripts/run.sh` from the project root. The script is idempotent — if a runtime is already up it will say so and exit 0.
3. Run `.qa/scripts/healthcheck.sh`. If it fails (non-zero exit, or the script's own retries time out), create `.qa/tickets/human-infra-<timestamp>.md` with the script output and **STOP** the workflow. Do **not** dispatch poc-writers against an unhealthy runtime.
4. Set `{{INFRA_STATUS}}` to a short string like `"live runtime RUNNING via .qa/scripts/run.sh — endpoint: <url from healthcheck output>; healthcheck OK"`.

The runtime stays up through Step 4 and Step 5. The orchestrator stops it after Step 5 (see "Post-loop infrastructure shutdown" below).

### Iteration

1. You **MUST** run `scripts/query-issues.sh suspected {{SEVERITIES}}` from the project root. Each line of stdout is the path to a suspected issue under one of the selected severities. If the output is empty → **LOOP EXIT**.
2. Take up to **3** paths from the query output. Spawn one poc-writer agent per path in **PARALLEL** (i.e. batch size 3, so at most 3 poc-writers run at once). Use this prompt template for each agent:

```
Your instructions are in agents/poc-writer.md - read it.
The issue is {{ISSUE_PATH_FROM_QUERY}}

Test-layer mapping for this project (decided by orchestrator — use these exactly, do not re-derive):
- L1: {{L1_LAYER}}
- L2: {{L2_LAYER}}
- L3: {{L3_LAYER}}

Infrastructure: {{INFRA_STATUS}}

Do NOT call .qa/scripts/run.sh, .qa/scripts/stop.sh, .qa/scripts/infra-start.sh, or .qa/scripts/infra-stop.sh — the orchestrator owns infrastructure lifecycle. If the runtime appears unhealthy during your test, create a human ticket and stop.

For test isolation (parallel poc-writers may share the same live runtime): use unique IDs derived from the current nanosecond timestamp or this issue's filename for any account, key, namespace, tenant, or other identifier your test creates. Do not hardcode IDs that could collide with a sibling poc-writer's test.
```

3. Wait for all agents in the batch to complete before starting the next iteration. The poc-writer may move the issue file between severity subdirs (e.g. to `invalid/` if can't-reproduce, or to a different severity dir if it corrected the severity) — that is expected.
4. Return to step 1. Do not assume the set of suspected issues stayed the same — the loop **MUST** re-run the query. Files the previous batch moved will not reappear; files whose severity changed to one outside `{{SEVERITIES}}` will also drop out.

**LOOP EXIT:** `scripts/query-issues.sh suspected {{SEVERITIES}}` returns an empty output.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh suspected {{SEVERITIES}}` is empty — no issue of a selected severity has `status: suspected`.
- [ ] Every issue in `{{SEVERITIES}}` that was suspected now has `status: reproduced` (still in its severity subdir) or `status: can't-reproduce` (moved under `.qa/issues/invalid/`).
- [ ] For every issue with `status: reproduced`, the `poc:` field **MUST** point to a test file in the **project's codebase** (not under `.qa/`) and the POC section **MUST** show `Test status: GREEN (passing)`.

## Step 5: Investigation

**LOOP** — skeptically investigate each reproduced bug. Repeat the iteration below until the exit condition is met.

### Iteration

1. You **MUST** run `scripts/query-issues.sh reproduced {{SEVERITIES}}` from the project root (reusing `{{SEVERITIES}}` from Step 4). Each line of stdout is the path to an issue file with `status: reproduced` under one of the selected severities. If the output is empty → **LOOP EXIT**.
2. Spawn one investigator agent per returned path in **PARALLEL** and wait for all of them to finish. Use this prompt template for each agent:

```
Your instructions are in agents/investigator.md - read it.
The issue is {{ISSUE_PATH_FROM_QUERY}}

Test-layer mapping for this project (decided by orchestrator — this is the source of truth when validating the poc-writer's level claim):
- L1: {{L1_LAYER}}
- L2: {{L2_LAYER}}
- L3: {{L3_LAYER}}

Infrastructure: {{INFRA_STATUS}}

Do NOT call .qa/scripts/run.sh, .qa/scripts/stop.sh, .qa/scripts/infra-start.sh, or .qa/scripts/infra-stop.sh — the orchestrator owns infrastructure lifecycle. The runtime above is already up; reuse it for any test re-run. If the runtime appears unhealthy, create a human ticket and stop.

For test isolation (parallel investigators may share the same live runtime): when re-running a poc-writer's test or writing a fresh exploratory check, use unique IDs derived from the current nanosecond timestamp or this issue's filename. Do not collide with sibling investigators.
```

3. Return to step 1. Do not assume the set of reproduced issues stayed the same — the loop **MUST** re-run the query.

**LOOP EXIT:** `scripts/query-issues.sh reproduced {{SEVERITIES}}` returns an empty output.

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

**VERIFY**:

- [ ] `scripts/query-issues.sh suspected` output is empty. `suspected` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] `scripts/query-issues.sh reproduced` output is empty. `reproduced` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] Allowed final statuses are exactly: `can't-reproduce`, `known`, `confirmed`, `challenged`, `out-of-scope`. Any other status is an error.
- [ ] Every issue with `status: confirmed` has a non-empty `poc:` field pointing to a test file in the project's codebase.
- [ ] If any condition above fails, report the specific issue file(s) and **STOP** — do not proceed to Phase B.

### Phase B — Report

Only enter this phase if every VERIFY condition above passed. You **MUST** tell the user:

- **Coverage**: how many targets reviewed, how many source files annotated.
- **Issues found**: total count (from `scripts/query-issues.sh --counts`).
- **Breakdown by final status**:
  - `confirmed` — real, verified bugs reaching in-scope behavior (list each with severity, title, file, and POC link)
  - `known` — real but already known issues (documented, audit-reported, or already fixed)
  - `challenged` — rejected findings with brief reason
  - `out-of-scope` — real bugs whose buggy code and effect both lie outside the user-specified scope (list informationally; severity reflects real impact)
  - `can't-reproduce` — could not be proven with POC
- **Human tickets**: any tickets in `.qa/tickets/human-*.md` needing attention.
- **Knowledge updates**: which tech-writer tickets were processed, which (if any) remain open.
- **Warnings**: any uncovered targets from Step 2, or any other warnings accumulated during the run.
