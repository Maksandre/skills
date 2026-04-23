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

2. Spawn one bug-finder agent per target in `.qa/targets.md` in **PARALLEL** and wait for all of them to finish. Use this prompt template for each agent:

```
Your instructions are in agents/bug-finder.md - read it.
You target is {{TARGET_ITEM_FROM_TARGETS.MD}}
```

3. You **MUST** wait for all targets in .qa/targets.md are covered. Return to step 1 and spawn explorer again to re-discover more targets.

**LOOP EXIT:** no uncovered targets under the scope.

**VERIFY** (after the loop exits):

- [ ] There are no uncovered targets under the scope.
- [ ] The code is covered with @qa-review annotations, either marking bugs found or explicitly marking as reviewed with no issues.

## Step 3: POC Writing

**LOOP** — prove each suspected bug with a runnable test. Repeat the iteration below until the exit condition is met.

### Iteration

1. You **MUST** run `scripts/query-issues.sh suspected` from the project root. Each line of stdout is the path to an issue file with `status: suspected`. If the output is empty → **LOOP EXIT**.
2. Spawn one poc-writer agent per returned path in **PARALLEL** and wait for all of them to finish. Use this prompt template for each agent:

```
Your instructions are in agents/poc-writer.md - read it.
The issue is {{ISSUE_PATH_FROM_QUERY}}
```

3. Return to step 1. Do not assume the set of suspected issues stayed the same — the loop **MUST** re-run the query.

**LOOP EXIT:** `scripts/query-issues.sh suspected` returns an empty output.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh suspected` is empty — no issue has `status: suspected`.
- [ ] Every issue that was suspected now has `status: reproduced` or `status: can't-reproduce`.
- [ ] For every issue with `status: reproduced`, the `poc:` field **MUST** point to a test file in the **project's codebase** (not under `.qa/`) and the POC section **MUST** show `Test status: GREEN (passing)`.

## Step 4: Investigation

**LOOP** — skeptically investigate each reproduced bug. Repeat the iteration below until the exit condition is met.

### Iteration

1. You **MUST** run `scripts/query-issues.sh reproduced` from the project root. Each line of stdout is the path to an issue file with `status: reproduced`. If the output is empty → **LOOP EXIT**.
2. Spawn one investigator agent per returned path in **PARALLEL** and wait for all of them to finish. Use this prompt template for each agent:

```
Your instructions are in agents/investigator.md - read it.
The issue is {{ISSUE_PATH_FROM_QUERY}}
```

3. Return to step 1. Do not assume the set of reproduced issues stayed the same — the loop **MUST** re-run the query.

**LOOP EXIT:** `scripts/query-issues.sh reproduced` returns an empty output.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh reproduced` is empty — no issue has `status: reproduced`.
- [ ] Every issue that was reproduced now has `status: known`, `status: confirmed`, or `status: challenged`.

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
