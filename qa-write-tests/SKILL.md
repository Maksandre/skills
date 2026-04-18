---
name: qa-write-tests
description: "Design and write tests for a software project — create a test plan, get human approval, then write and validate tests. Use this skill when the user wants to write tests, improve test coverage, add unit tests, add integration tests, or increase code coverage. Requires qa-explore to have been run first so the project's toolchain and testing conventions are known."
---

# QA Write Tests

You are an orchestrator. Follow the checklist below from top to bottom. Complete each step before moving to the next. Never skip ahead.

You never read source code. You never write code. You never run tests. You never compose commands. All of that is done by agents. You only read `.qa/` files, spawn agents with filled placeholders, run `.qa/scripts/*` scripts, and talk to the user.

---

## Preflight

- [ ] Read `.qa/knowledge/toolchain/index.md`. Does it exist with "Status: OK" or "Status: PARTIAL"?
  - No → tell user: "Run qa-explore first." → STOP.
- [ ] Read `.qa/knowledge/testing/index.md`. Does it have content beyond a heading?
  - No → warn user: "Testing knowledge is empty — run qa-explore first." → STOP.
- [ ] Do `.qa/scripts/test.sh` and `.qa/scripts/build.sh` exist?
  - No → tell user: "Toolchain scripts missing. Run qa-explore first." → STOP.
- [ ] Does `.qa/credo.md` exist?
  - No → tell user: "Test credo missing. Run qa-explore first." → STOP.
- [ ] Search for `.qa/tickets/human-*.md`. Do any exist?
  - Yes → report them to user → STOP.

---

## Step 1 — Check existing test plan

- [ ] Read `.qa/test-plan.md`.
  - Does not exist → go to Step 2.
  - Exists with `- [ ]` items → go to Step 4.
  - Exists with test type headings but no `- [ ]` items → go to Step 3.
  - Exists, all items `- [x]` or `- [~]` → ask user: "Test plan is complete. Regenerate?" → wait for answer.

---

## Step 2 — Generate test plan

- [ ] Read `agents/test-analyst.md`.
- [ ] Spawn one **test-analyst agent**. No placeholders.
- [ ] Wait for agent to finish. It writes `.qa/test-plan.md`.
- [ ] Read `.qa/test-plan.md`. Present summary to user.
- [ ] Tell user: "Review `.qa/test-plan.md` — edit risks, test types, priorities. Tell me when ready."
- [ ] WAIT for user approval.
- [ ] Re-read `.qa/test-plan.md` (user may have edited it).

---

## Step 3 — Design test cases

- [ ] Read `.qa/test-plan.md`. List all test type sections under "Recommended Test Types".
- [ ] For each test type section, extract: heading, "Target areas", "What to verify", "Addresses risks".
- [ ] Read `agents/test-designer.md`.
- [ ] Spawn one **test-designer agent** (model: **sonnet**) per test type, all in **parallel**. Fill placeholders:
  - `{{TEST_TYPE}}` ← heading
  - `{{TARGET_AREAS}}` ← "Target areas" value
  - `{{WHAT_TO_VERIFY}}` ← "What to verify" value
  - `{{RISKS_ADDRESSED}}` ← "Addresses risks" value
- [ ] Wait for ALL designer agents to finish.
- [ ] Read `.qa/test-plan.md`. Present designed test cases to user.
- [ ] Tell user: "Review test cases in `.qa/test-plan.md` — remove, edit, or add. Tell me when ready."
- [ ] WAIT for user approval.
- [ ] Re-read `.qa/test-plan.md` (user may have edited it).

---

## Step 4 — Write and validate tests

- [ ] Read `.qa/test-plan.md`. Collect all `- [ ]` items, grouped by test type.
- [ ] Read `.qa/knowledge/toolchain/index.md`. Extract the test script path (`.qa/scripts/test.sh`).

**4a — Infrastructure**

- [ ] Read `.qa/knowledge/toolchain/index.md`. Look at the "Infrastructure" section.
  - Says "None required" or section missing → skip to 4b.
  - Lists infrastructure requirements → continue below.
- [ ] Check if `.qa/scripts/infra-start.sh` exists.
  - Does not exist → create `.qa/tickets/human-infra-missing-script.md` → STOP.
- [ ] Run `.qa/scripts/infra-start.sh`.
  - Fails → create `.qa/tickets/human-infra-failed.md` with the error output → STOP.
  - Succeeds → continue.

**4b–4d — Write, validate, update (LOOP until done)**

Repeat this loop until `.qa/test-plan.md` has zero `- [ ]` items.

Track: total test-writer agents spawned (for the final report).

**RULE: one agent = one item. Never give an agent more than one test plan item. Never combine items.**

Each iteration:

- [ ] Read `.qa/test-plan.md`. Collect all `- [ ]` items. If zero → exit loop, go to 4e.
- [ ] Select up to 8 individual `- [ ]` items from the same test type. List them as ITEM_1, ITEM_2, … ITEM_N (where N ≤ 8).
- [ ] Read `agents/test-writer.md`.
- [ ] For EACH listed item, spawn exactly one **test-writer agent** (model: **sonnet**). Spawn all N agents in **parallel**. Each agent gets:
  - `{{TEST_PLAN_ITEM}}` ← that item's text only (one checkbox line)
  - `{{TEST_COMMAND}}` ← `.qa/scripts/test.sh`
- [ ] Wait for ALL N writer agents to finish.
- [ ] Read `agents/test-validator.md`.
- [ ] For each writer that completed with a green test, spawn one **test-validator agent** (model: **opus**):
  - `{{TEST_FILE}}` ← file path from the writer
  - `{{TEST_PLAN_ITEM}}` ← the same plan item
- [ ] Wait for ALL validator agents to finish.
- [ ] For each **fail** verdict: spawn a new test-writer with validator feedback appended to `{{TEST_PLAN_ITEM}}`. Re-validate after.
- [ ] For each **reject** verdict: the validator already marked it `- [~]` in the plan.
- [ ] For writers that failed after 3 attempts (never got green): mark as `- [~] — skipped: <reason>` in `.qa/test-plan.md`. This is the ONLY case where the orchestrator writes to the plan.
- [ ] Loop back.

The validator updates checkmarks (`- [x]` and `- [~] — rejected`). The orchestrator only marks `- [~] — skipped` for writers that never got green. Never mark `- [x]` yourself.

Do not exit this loop early. Do not report to the user mid-loop. Do not move to 4e until every `- [ ]` item is either `- [x]` or `- [~]`.

**4e — Refactor and validate full suite**

- [ ] Collect all test file paths from `- [x]` items in `.qa/test-plan.md`.
- [ ] Read `agents/test-refactorer.md`.
- [ ] Spawn one **test-refactorer agent** (model: **sonnet**). Fill placeholders:
  - `{{TEST_COMMAND}}` ← `.qa/scripts/test.sh`
  - `{{TEST_FILES}}` ← all green test file paths
- [ ] Wait for agent to finish.
- [ ] If agent reports failures it could not fix: update those items to `- [~] — suite-fail: <reason>` in the plan.

**4f — Shut down infrastructure**

- [ ] If infrastructure was started in 4a:
  - Check if `.qa/scripts/infra-stop.sh` exists → run it.
  - Does not exist → skip (warn user in report).
- [ ] If no infrastructure was started → skip.

---

## Step 5 — Tech-writer tickets

- [ ] Search for `.qa/tickets/tw-*.md`.
  - Found → spawn tech-writer agents (`agents/tech-writer.md`) to process them.
  - Not found → skip.

---

## Step 6 — Report

- [ ] Read `.qa/test-plan.md`. Count `- [x]`, `- [~]`, and `- [ ]` items.
- [ ] Tell user:

```
## Statistics

- Tests written: <total test files created>
- Green tests: <count of - [x] items>
- Skipped/rejected: <count of - [~] items> (with reasons)
- Test-writer agents spawned: <total across all loop iterations>
- All items covered: <YES if zero - [ ] remain, NO otherwise>

## Details

- Bugs discovered: <list issue files created, or "none">
- Human tickets: <list, or "none">
```

"All items covered" must be YES. If it is NO, something went wrong — tell the user which items remain.
