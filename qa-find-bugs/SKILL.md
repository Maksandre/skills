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

    ask_sev        [shape=box     label="AskUserQuestion: which severities?\nhigh / high+medium / all\n=> {{SEVERITIES}}"];

    poc_query      [shape=box     label="Step 3 (LOOP): run\nquery-issues.sh suspected {{SEVERITIES}}"];
    poc_empty      [shape=diamond label="output empty?"];
    poc_writers    [shape=box     label="Spawn up to 3 poc-writers\nPARALLEL (batch=3),\nwait for batch\n(may move issue files)"];
    verify3        [shape=box     label="VERIFY (Step 3):\nno suspected; reproduced have\ngreen POC in project tests"];

    inv_query      [shape=box     label="Step 4 (LOOP): run\nquery-issues.sh reproduced {{SEVERITIES}}"];
    inv_empty      [shape=diamond label="output empty?"];
    investigators  [shape=box     label="Spawn one investigator per path,\nPARALLEL, wait for all"];
    verify4        [shape=box     label="VERIFY (Step 4):\nno reproduced; all\nknown/confirmed/challenged"];

    final          [shape=box     label="Step 5 (VERIFY): run --counts,\nquery suspected & reproduced (must be empty),\nread confirmed for poc:"];
    final_ok       [shape=diamond label="All VERIFY conditions pass?"];
    stop_final     [shape=box style=filled fillcolor=lightcoral label="Report failing issue files, STOP"];

    summary        [shape=box style=filled fillcolor=lightgreen label="Step 5 (REPORT): summary\n(coverage, issues, tickets, warnings)"];

    start -> preflight -> pf_ok;
    pf_ok -> stop_pf  [label="no"];
    pf_ok -> explorer [label="yes"];

    explorer -> expl_result;
    expl_result -> verify2 [label="No new targets\n(LOOP EXIT)"];
    expl_result -> bug_finders [label="New target groups: <G> (<T> targets)"];
    bug_finders -> mark_done -> drained;
    drained -> bug_finders [label="no — replenish window"];
    drained -> explorer [label="yes — re-run explorer"];

    verify2 -> ask_sev -> poc_query;
    poc_query -> poc_empty;
    poc_empty -> verify3 [label="yes (LOOP EXIT)"];
    poc_empty -> poc_writers [label="no"];
    poc_writers -> poc_query [label="re-query"];

    verify3 -> inv_query -> inv_empty;
    inv_empty -> verify4 [label="yes (LOOP EXIT)"];
    inv_empty -> investigators [label="no"];
    investigators -> inv_query [label="re-query"];

    verify4 -> final -> final_ok;
    final_ok -> stop_final [label="no"];
    final_ok -> summary [label="yes"];
}
```

Copy this checklist and track your progress:

```
- [ ] Step 1: Preflight
- [ ] Step 2: Discover and Find Bugs
- [ ] Step 3: POC Writing
- [ ] Step 4: Investigation
- [ ] Step 5: Verify and Report
```

## Keywords

Keyword definitions (MUST, MUST NOT, SHOULD, MAY, STOP, LOOP, LOOP EXIT, VERIFY, PARALLEL) live in `references/keywords.md`. Read that file once at the start of the run; obey them literally throughout.

## Invoke variables

These session variables are referenced throughout the workflow. Resolve them once and reuse.

- **`{{SCOPE}}`** — set in Step 1. Either a path validated against the project root (e.g. `/backend/src`) or the literal string `the whole project`. Lifetime: entire run.
- **`{{SEVERITIES}}`** — set in Step 3 via `AskUserQuestion`. Comma-separated list of severities to process (`high`, `high,medium`, or `high,medium,low`). Lifetime: Step 3 onward.
- **`{{GROUP_BLOCK_FROM_TARGETS.MD}}`** — per bug-finder spawn. The verbatim group block from `.qa/targets.md`: one `- [ ] Group: …` line plus its indented numbered items. Lifetime: one bug-finder invocation.
- **`{{ISSUE_PATH_FROM_QUERY}}`** — per poc-writer / investigator spawn. One line of `scripts/query-issues.sh` output (a path under `.qa/issues/`). Lifetime: one agent invocation.

## Orchestrator Rules

- You **MUST NOT** review code, modify source files, create issue files, or write POCs yourself. All of that is delegated to subagents.
- You **MUST** execute steps in numeric order. You **MUST NOT** skip a step unless the step itself says so (e.g., "SHOULD skip if the input is empty").
- You **MUST** wait for every spawned agent to complete before moving to the next step.
- You **MUST** surface any human tickets created during the run

# The Workflow

## Step 1: Preflight

1. You **MUST** run `scripts/preflight.sh` from the project root and act on its output:

- If the final line is `RESULT: CONTINUE` (exit 0): print the script's output to the user and proceed to Step 2.
- If the final line begins with `RESULT: STOP` (exit 1): print the script's output to the user and **STOP** immediately.

2. Invoke and validate scope from user's message. For example: `/qa-find-bugs in /backend/src`: {{SCOPE}} variable is `/backend/src`. Validate such path exists and print back: "The scope is /backend/src".

If scope is not defined the {{SCOPE}} is the whole project.
If scope is not exists - print "The scope is not exists" and **STOP** immediately.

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
- `No new targets` — **LOOP EXIT**. End the workflow here and proceed to Step 5 (Verify and Report). Do not run bug-finders, POC writing, investigation, or any later step, because there is nothing new to process.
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

## Step 3: POC Writing

**LOOP** — prove each suspected bug with a runnable test. Repeat the iteration below until the exit condition is met.

### Pre-loop: ask the user which severities to process

Before the loop starts, you **MUST** ask the user which severity levels they want POCs for. Use the `AskUserQuestion` tool with these options:

- `high` only
- `high + medium`
- `all (high + medium + low)`

Store the answer as a comma-separated list `{{SEVERITIES}}` (e.g. `high`, `high,medium`, `high,medium,low`). Suspected issues whose severity is not in `{{SEVERITIES}}` are **skipped entirely in this step** — they stay `suspected` and are surfaced in the Step 5 summary as "deferred".

### Iteration

1. You **MUST** run `scripts/query-issues.sh suspected {{SEVERITIES}}` from the project root. Each line of stdout is the path to a suspected issue under one of the selected severities. If the output is empty → **LOOP EXIT**.
2. Take up to **3** paths from the query output. Spawn one poc-writer agent per path in **PARALLEL** (i.e. batch size 3, so at most 3 poc-writers run at once). Use this prompt template for each agent:

```
Your instructions are in agents/poc-writer.md - read it.
The issue is {{ISSUE_PATH_FROM_QUERY}}
```

3. Wait for all agents in the batch to complete before starting the next iteration. The poc-writer may move the issue file between severity subdirs (e.g. to `invalid/` if can't-reproduce, or to a different severity dir if it corrected the severity) — that is expected.
4. Return to step 1. Do not assume the set of suspected issues stayed the same — the loop **MUST** re-run the query. Files the previous batch moved will not reappear; files whose severity changed to one outside `{{SEVERITIES}}` will also drop out.

**LOOP EXIT:** `scripts/query-issues.sh suspected {{SEVERITIES}}` returns an empty output.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh suspected {{SEVERITIES}}` is empty — no issue of a selected severity has `status: suspected`.
- [ ] Every issue in `{{SEVERITIES}}` that was suspected now has `status: reproduced` (still in its severity subdir) or `status: can't-reproduce` (moved under `.qa/issues/invalid/`).
- [ ] For every issue with `status: reproduced`, the `poc:` field **MUST** point to a test file in the **project's codebase** (not under `.qa/`) and the POC section **MUST** show `Test status: GREEN (passing)`.

## Step 4: Investigation

**LOOP** — skeptically investigate each reproduced bug. Repeat the iteration below until the exit condition is met.

### Iteration

1. You **MUST** run `scripts/query-issues.sh reproduced {{SEVERITIES}}` from the project root (reusing `{{SEVERITIES}}` from Step 3). Each line of stdout is the path to an issue file with `status: reproduced` under one of the selected severities. If the output is empty → **LOOP EXIT**.
2. Spawn one investigator agent per returned path in **PARALLEL** and wait for all of them to finish. Use this prompt template for each agent:

```
Your instructions are in agents/investigator.md - read it.
The issue is {{ISSUE_PATH_FROM_QUERY}}
```

3. Return to step 1. Do not assume the set of reproduced issues stayed the same — the loop **MUST** re-run the query.

**LOOP EXIT:** `scripts/query-issues.sh reproduced {{SEVERITIES}}` returns an empty output.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh reproduced {{SEVERITIES}}` is empty — no issue of a selected severity has `status: reproduced`.
- [ ] Every issue of a selected severity that was reproduced now has `status: known`, `status: confirmed`, or `status: challenged`.

## Step 5: Verify and Report

This step has two phases: **VERIFY** completeness across all issues, then **REPORT** the summary on success. The verification gate fails closed — if any condition is unmet, **STOP** without reporting.

### Phase A — Verify

1. You **MUST** run `scripts/query-issues.sh --counts` and record the summary.
2. You **MUST** run `scripts/query-issues.sh suspected` and `scripts/query-issues.sh reproduced`.
3. You **MUST** run `scripts/query-issues.sh confirmed` and, for each returned path, read the file to check the `poc:` field.

**VERIFY**:

- [ ] `scripts/query-issues.sh suspected` output is empty. `suspected` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] `scripts/query-issues.sh reproduced` output is empty. `reproduced` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] Allowed final statuses are exactly: `can't-reproduce`, `known`, `confirmed`, `challenged`. Any other status is an error.
- [ ] Every issue with `status: confirmed` has a non-empty `poc:` field pointing to a test file in the project's codebase.
- [ ] If any condition above fails, report the specific issue file(s) and **STOP** — do not proceed to Phase B.

### Phase B — Report

Only enter this phase if every VERIFY condition above passed. You **MUST** tell the user:

- **Coverage**: how many targets reviewed, how many source files annotated.
- **Issues found**: total count (from `scripts/query-issues.sh --counts`).
- **Breakdown by final status**:
  - `confirmed` — real, verified bugs (list each with severity, title, file, and POC link)
  - `known` — real but already known issues
  - `challenged` — rejected findings with brief reason
  - `can't-reproduce` — could not be proven with POC
- **Human tickets**: any tickets in `.qa/tickets/human-*.md` needing attention.
- **Knowledge updates**: which tech-writer tickets were processed, which (if any) remain open.
- **Warnings**: any uncovered targets from Step 2, or any other warnings accumulated during the run.
