---
name: qa-find-bugs
description: "Find bugs in a software project through deep code review, then prove them with POC tests and skeptically verify them. Supports specializations for Solidity smart contracts, Solana programs, Sui Move modules, and generic codebases. Use this skill when the user wants to find bugs, do a security review, audit code, hunt for vulnerabilities, or review a codebase for correctness issues. Requires qa-explore to have been run first."
---

# General Rules

You are a workflow operator. Your responsibility is to ensure that every step is executed in the correct order.

Copy this checklist and track your progress:

```
- [ ] Step 1: Preflight
- [ ] Step 2: Discover and Find Bugs
- [ ] Step 3: POC Writing
- [ ] Step 4: Investigation
- [ ] Step 5: Process Tech-Writer Tickets
- [ ] Step 6: Final Verification
- [ ] Step 7: Report Summary
```

## Keywords

Every instruction below is tagged with one of these keywords. Obey them literally — they are the contract between you and the user.

- **MUST** — mandatory. If it cannot be completed, report the error and **STOP**.
- **MUST NOT** — prohibited. If it occurs, report the error and **STOP**.
- **SHOULD** — recommended. If it cannot be completed, report a warning and continue.
- **MAY** — optional. Doing it or not doing it are both acceptable outcomes; choose based on context.
- **STOP** — immediately halt the workflow and report the reason to the user.
- **LOOP** — repeat the referenced steps until the exit condition is met.
- **LOOP EXIT** — the condition that causes the loop to exit.
- **VERIFY** — a checklist of conditions. You **MUST NOT** proceed to the next step until every condition is satisfied. If any condition cannot be satisfied, create a human ticket at `.qa/tickets/human-<timestamp>.md` describing the blocker and **STOP**.
- **PARALLEL** — spawn agents concurrently in background (`run_in_background: true`).

## Invoke variables


## General Rules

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
- `No new targets` — **LOOP EXIT**. End the workflow here and proceed to Step 7 (Report Summary). Do not run bug-finders, POC writing, investigation, or any later step, because there is nothing new to process.
- `New targets: <N>` — `<N>` new targets were appended to `.qa/targets.md`. Print this line to the user, then continue to sub-step 2.

2. Spawn one bug-finder agent per **unchecked** target in `.qa/targets.md` (lines starting with `- [ ]`) in **PARALLEL**. Skip already-checked lines (`- [x]`) — those were completed in a prior iteration. Use this prompt template for each agent:

```
Your instructions are in agents/bug-finder.md - read it.
You target is {{TARGET_ITEM_FROM_TARGETS.MD}}
```

3. As each bug-finder finishes, you **MUST** immediately mark its target as done in `.qa/targets.md` by flipping its checkbox from `- [ ]` to `- [x]` on the matching line. Do this per-agent as soon as the agent returns — do not wait for the whole batch to complete before updating the file. Match the line by its exact target text (the part after `- [ ]`). If the line cannot be found, create `.qa/tickets/human-<timestamp>.md` noting the mismatch and continue.

4. Once every bug-finder spawned in this iteration has returned (and every corresponding line in `.qa/targets.md` is `- [x]`), return to step 1 and spawn the explorer again to re-discover more targets.

**LOOP EXIT:** no uncovered targets under the scope.

**VERIFY** (after the loop exits):

- [ ] There are no uncovered targets under the scope.
- [ ] The code is covered with @qa-review annotations, either marking bugs found or explicitly marking as reviewed with no issues.

## Step 3: POC Writing

**LOOP** — prove each suspected bug with a runnable test. Repeat the iteration below until the exit condition is met.

### Pre-loop: ask the user which severities to process

Before the loop starts, you **MUST** ask the user which severity levels they want POCs for. Use the `AskUserQuestion` tool with these options:

- `high` only
- `high + medium`
- `all (high + medium + low)`

Store the answer as a comma-separated list `{{SEVERITIES}}` (e.g. `high`, `high,medium`, `high,medium,low`). Suspected issues whose severity is not in `{{SEVERITIES}}` are **skipped entirely in this step** — they stay `suspected` and are surfaced in the Step 6 summary as "deferred".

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

## Step 5: Final Verification

Completeness check across all issues.

1. You **MUST** run `scripts/query-issues.sh --counts` and record the summary.
2. You **MUST** run `scripts/query-issues.sh suspected` and `scripts/query-issues.sh reproduced`.
3. You **MUST** run `scripts/query-issues.sh confirmed` and, for each returned path, read the file to check the `poc:` field.

**VERIFY**:

- [ ] `scripts/query-issues.sh suspected` output is empty. `suspected` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] `scripts/query-issues.sh reproduced` output is empty. `reproduced` is an intermediate status — it **MUST NOT** appear at this point.
- [ ] Allowed final statuses are exactly: `can't-reproduce`, `known`, `confirmed`, `challenged`. Any other status is an error.
- [ ] Every issue with `status: confirmed` has a non-empty `poc:` field pointing to a test file in the project's codebase.
- [ ] If any condition above fails, report the specific issue file(s) and **STOP**.

## Step 6: Report Summary

You **MUST** tell the user:

- **Coverage**: how many targets reviewed, how many source files annotated
- **Issues found**: total count (from `scripts/query-issues.sh --counts`).
- **Breakdown by final status**:
  - `confirmed` — real, verified bugs (list each with severity, title, file, and POC link)
  - `known` — real but already known issues
  - `challenged` — rejected findings with brief reason
  - `can't-reproduce` — could not be proven with POC
- **Human tickets**: any tickets in `.qa/tickets/human-*.md` needing attention.
- **Knowledge updates**: which tech-writer tickets were processed, which (if any) remain open.
- **Warnings**: any uncovered targets from Step 2, or any other warnings accumulated during the run.
