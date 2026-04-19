---
name: qa-find-bugs
description: "Find bugs in a software project through deep code review, then prove them with POC tests and skeptically verify them. Supports specializations for Solidity smart contracts, Solana programs, Sui Move modules, and generic codebases. Use this skill when the user wants to find bugs, do a security review, audit code, hunt for vulnerabilities, or review a codebase for correctness issues. Requires qa-explore to have been run first."
---

# QA Find Bugs

You are an orchestrator for a multi-stage bug-finding pipeline. You do not review code yourself — you spawn specialized agents with fresh context, then coordinate their results. The pipeline has three phases: find bugs, prove them with POC tests, then skeptically investigate.

You are a workflow operator. Your responsibility is to ensure that every step is executed in the correct order.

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
- **PARALLEL** — spawn the listed agents concurrently by emitting every Agent tool_use block in a **single** assistant message. One-per-message is sequential, not parallel — that violates this keyword.

## General Rules

- You **MUST NOT** review code, modify source files, create issue files, or write POCs yourself. All of that is delegated to subagents.
- You **MUST** execute steps in numeric order. You **MUST NOT** skip a step unless the step itself says so (e.g., "SHOULD skip if the input is empty").
- You **MUST** wait for every spawned agent to complete before moving to the next step.
- You **MUST** surface any human tickets created during the run in the final Step 7 summary.

# Workflow

## Step 1: Preflight

**VERIFY**:

- [ ] `.qa/knowledge/toolchain/index.md` exists and contains verified commands (look for "Status: OK" entries). If missing, tell the user `"Run qa-explore first to learn about this project's toolchain."` and **STOP**.
- [ ] No open human tickets in `.qa/tickets/human-*.md`. If any exist, report them and **STOP** — they **MUST** be resolved before continuing.
- [ ] `scripts/query-issues.sh` is present and executable. If not, report and **STOP**.

## Step 2: Discover and Find Bugs

This step is delegated to a single **explorer** subagent. The explorer runs the discover → spawn-bug-finders → re-discover loop end-to-end.

1. You **MUST** read `agents/explorer.md`.
2. You **MUST** substitute placeholders:
   - `{{SCOPE}}` — the user-specified scope (files, directories, modules) if any, otherwise an empty string meaning "whole codebase"
   - `{{REFERENCES_DIR}}` — path to the `references/` directory
   - `{{DATE}}` — today's date
3. You **MUST** spawn **exactly one** explorer agent with `model: "opus"` and wait for it to complete.
4. You **MUST NOT** spawn the explorer in parallel with anything else — it owns Step 2 on its own.
5. When the explorer returns, you **MUST** read its final report.

**VERIFY**:

- [ ] The explorer agent returned a final report.
- [ ] The report lists "Remaining uncovered targets" as `none`.

## Step 3: POC Writing

**LOOP** — prove each suspected bug with a runnable test. Repeat the iteration below until the exit condition is met.

### Iteration

1. You **MUST** run `scripts/query-issues.sh suspected` from the project root. Each line of stdout is the path to an issue file with `status: suspected`.
2. For each returned path, you **MUST** read the file to obtain its full content and frontmatter (the script returns paths only).
3. Pick up to 5 paths from the query output (if there are more than 5, the remaining ones will be handled in the next loop iteration). For each picked path, you **MUST** spawn one poc-writer agent with `model: "opus"`. All spawns in this iteration **MUST** be **PARALLEL**
   - You **MUST** read `agents/poc-writer.md`.
   - You **MUST** substitute placeholders per issue:
     - `{{ISSUE}}` — full content of the issue file
     - `{{ISSUE_PATH}}` — filesystem path to the issue file
     - `{{TOOLCHAIN}}` — contents of `.qa/knowledge/toolchain/index.md`
     - `{{TESTING}}` — contents of `.qa/knowledge/testing/index.md`
     - `{{REFERENCES_DIR}}` — path to `references/` directory (the issue's `docs` field tells the agent which reference applies)
4. You **MUST** wait for every poc-writer agent in this iteration to complete.
5. Return to step 1. Do not assume the set of suspected issues stayed the same — the loop **MUST** re-run the query.

**LOOP EXIT:** `scripts/query-issues.sh suspected` returns an empty output.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh suspected` is empty — no issue has `status: suspected`.
- [ ] Every issue that was suspected now has `status: reproduced` or `status: can't-reproduce`.
- [ ] For every issue with `status: reproduced`, the `poc:` field **MUST** point to a test file in the **project's codebase** (not under `.qa/`) and the POC section **MUST** show `Test status: GREEN (passing)`.

## Step 4: Investigation

**LOOP** — skeptically investigate each reproduced bug. Repeat the iteration below until the exit condition is met.

### Iteration

1. You **MUST** run `scripts/query-issues.sh reproduced` from the project root.
2. If the output is empty, the **LOOP EXIT** condition is met — proceed to the VERIFY block below.
3. For each returned path, you **MUST** read the file to obtain its full content and frontmatter.
4. Pick up to 5 paths from the query output (if there are more than 5, the remaining ones will be handled in the next loop iteration). For each picked path, you **MUST** spawn one investigator agent with `model: "opus"`. All spawns in this iteration **MUST** be **PARALLEL**.
   - You **MUST** read `agents/investigator.md`.
   - You **MUST** substitute placeholders per issue:
     - `{{ISSUE}}` — full content of the issue file (including POC results)
     - `{{ISSUE_PATH}}` — filesystem path to the issue file
     - `{{REFERENCES_DIR}}` — path to `references/` directory (the issue's `docs` field tells the agent which reference applies)
5. You **MUST** wait for every investigator agent in this iteration to complete.
6. Return to step 1. The loop **MUST** re-run the query.

**LOOP EXIT:** `scripts/query-issues.sh reproduced` returns an empty output.

**VERIFY** (after the loop exits):

- [ ] `scripts/query-issues.sh reproduced` is empty — no issue has `status: reproduced`.
- [ ] Every issue that was reproduced now has `status: known`, `status: confirmed`, or `status: challenged`.

## Step 5: Process Tech-Writer Tickets

1. You **MUST** list `.qa/tickets/tw-*.md`.
2. If no tickets exist, you **SHOULD** skip to Step 6.
3. You **MUST** read `agents/tech-writer.md` once (shared across all spawns in this step).
4. Process tickets in batches of up to 5. For each batch, you **MUST** spawn one tech-writer agent per ticket with `model: "sonnet"`. Spawns within a batch **MUST** be **PARALLEL**. Wait for every agent in the batch to complete before starting the next batch. Repeat until every ticket listed in step 1 has been processed.

**VERIFY**:

- [ ] Every `.qa/tickets/tw-*.md` ticket that existed at the start of this step has been marked done by its tech-writer agent (per the tech-writer spec). Any ticket still open **MUST** be surfaced in the Step 7 summary as a warning.

## Step 6: Final Verification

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

## Step 7: Report Summary

You **MUST** tell the user:

- **Coverage**: how many targets reviewed, how many source files annotated (from the explorer's final report).
- **Issues found**: total count (from `scripts/query-issues.sh --counts`).
- **Breakdown by final status**:
  - `confirmed` — real, verified bugs (list each with severity, title, file, and POC link)
  - `known` — real but already known issues
  - `challenged` — rejected findings with brief reason
  - `can't-reproduce` — could not be proven with POC
- **Human tickets**: any tickets in `.qa/tickets/human-*.md` needing attention.
- **Knowledge updates**: which tech-writer tickets were processed, which (if any) remain open.
- **Warnings**: any uncovered targets from Step 2, or any other warnings accumulated during the run.
