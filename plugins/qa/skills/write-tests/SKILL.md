---
name: write-tests
description: "Design and write tests for a software project — create a test plan, get human approval, then write and validate tests. Use this skill when the user wants to write tests, improve test coverage, add unit tests, add integration tests, or increase code coverage. Requires the qa onboarding skill to have been run first so the project's toolchain and testing conventions are known."
---

# QA Write Tests

You are an orchestrator. Follow the checklist below from top to bottom. Complete each step before moving to the next. Never skip ahead.

Your role and the rules that bind you are the shared QA orchestrator contract in `${CLAUDE_PLUGIN_ROOT}/references/orchestrator-contract.md`, and the keyword vocabulary it uses (MUST, MUST NOT, STOP, WAIT, PARALLEL, …) is in `${CLAUDE_PLUGIN_ROOT}/references/keywords.md`. (`${CLAUDE_PLUGIN_ROOT}` is the qa plugin root; if your runtime did not substitute it, it is two directories up from this skill's base directory.) Read them once before you begin. In short: you only read `.qa/` files, spawn registered plugin agents with per-run context as the prompt, run `.qa/scripts/*` scripts, and talk to the user; all code reading, writing, and test execution is done by agents.

## Workflow

```dot
digraph qa_write_tests {
    rankdir=TB;
    node [fontsize=10];

    start          [shape=box     label="qa write-tests invoked"];
    preflight      [shape=box     label="Preflight:\ntoolchain index OK/PARTIAL,\ntesting index has content,\ntest.sh + build.sh exist,\ncredo.md exists,\nno open human tickets,\nresolve + validate {{SCOPE}}"];
    pf_ok          [shape=diamond label="All preflight checks pass\nand SCOPE valid?"];
    stop_pf        [shape=box style=filled fillcolor=lightcoral label="Tell user the cause, STOP\n(usually: run qa onboarding first,\nresolve human tickets,\nor invalid scope path)"];

    s1_read        [shape=box     label="Step 1: read .qa/test-plan.md"];
    s1_state       [shape=diamond label="test-plan.md state?"];
    s1_ask         [shape=box     label="Ask user: regenerate test plan?"];
    s1_ans         [shape=diamond label="user says regenerate?"];

    s2_analyst     [shape=box     label="Step 2: spawn test-analyst\nwith {{SCOPE}}, wait,\npresent summary"];
    s2_gate        [shape=diamond label="User approves test plan?\n(blocking wait)"];
    s2_reread      [shape=box     label="Re-read .qa/test-plan.md\n(user may have edited)"];

    s3_parse       [shape=box     label="Step 3: extract each\n'Recommended Test Type' section\n(heading + target areas + verify + risks)"];
    s3_designers   [shape=box     label="Spawn one test-designer\nper test type, PARALLEL,\nwait for all"];
    s3_gate        [shape=diamond label="User approves test cases?\n(blocking wait)"];
    s3_reread      [shape=box     label="Re-read .qa/test-plan.md"];

    s4_collect     [shape=box     label="Step 4: collect all - [ ] items\n(grouped by test type)"];
    s4a_required   [shape=diamond label="4a: infra section\nlists requirements?"];
    s4a_script     [shape=diamond label="infra-start.sh exists\nand runs OK?"];
    s4a_stop       [shape=box style=filled fillcolor=lightcoral label="Create human-infra-*.md ticket,\nSTOP"];

    s4_loop        [shape=box     label="4b-4d (LOOP):\nselect up to 8 - [ ] items\nfrom the same test type\n(1 agent = 1 item, never combine)"];
    s4_remain      [shape=diamond label="Any - [ ] items remain?"];
    s4_writers     [shape=box     label="Spawn N test-writer agents\nin PARALLEL, wait for all"];
    s4_validators  [shape=box     label="Spawn test-validator agents\nper green test, PARALLEL,\nwait for all"];
    s4_verdict     [shape=diamond label="Any fail verdicts?"];
    s4_attempts    [shape=diamond label="Failed item hit\n3 attempts without green?"];
    s4_skip        [shape=box     label="Mark - [~] — skipped: <reason>\n(orchestrator only writes this)"];
    s4_retry       [shape=box     label="Re-spawn test-writer with\nvalidator feedback appended"];

    s4e            [shape=box     label="4e: spawn test-refactorer once\nwith all green test files,\nwait for completion"];
    s4f            [shape=diamond label="4f: infra was started in 4a?"];
    s4f_stop       [shape=box     label="Run infra-stop.sh\n(warn if missing)"];

    s5            [shape=diamond  label="Step 5: any tw-*.md tickets?"];
    s5_writers    [shape=box      label="Spawn tech-writer agents\nto process tickets"];

    s6            [shape=box style=filled fillcolor=lightgreen label="Step 6: report stats\n(tests written, green/skipped,\nbugs, tickets, all-covered = YES)"];

    start -> preflight -> pf_ok;
    pf_ok -> stop_pf [label="no"];
    pf_ok -> s1_read [label="yes"];

    s1_read -> s1_state;
    s1_state -> s2_analyst [label="not exist"];
    s1_state -> s4_collect [label="has - [ ] items"];
    s1_state -> s3_parse   [label="headings only"];
    s1_state -> s1_ask     [label="all - [x] / - [~]"];
    s1_ask -> s1_ans;
    s1_ans -> s2_analyst [label="yes"];
    s1_ans -> s6        [label="no"];

    s2_analyst -> s2_gate;
    s2_gate -> s2_analyst [label="not yet"];
    s2_gate -> s2_reread  [label="approved"];
    s2_reread -> s3_parse;

    s3_parse -> s3_designers -> s3_gate;
    s3_gate -> s3_designers [label="not yet"];
    s3_gate -> s3_reread    [label="approved"];
    s3_reread -> s4_collect;

    s4_collect -> s4a_required;
    s4a_required -> s4a_script [label="yes"];
    s4a_required -> s4_loop    [label="None / missing"];
    s4a_script -> s4a_stop [label="no"];
    s4a_script -> s4_loop  [label="yes"];

    s4_loop -> s4_remain;
    s4_remain -> s4e        [label="no (LOOP EXIT)"];
    s4_remain -> s4_writers [label="yes"];
    s4_writers -> s4_validators -> s4_verdict;
    s4_verdict -> s4_loop     [label="no — next iteration"];
    s4_verdict -> s4_attempts [label="yes"];
    s4_attempts -> s4_skip   [label="yes"];
    s4_attempts -> s4_retry  [label="no"];
    s4_skip -> s4_loop  [label="next iteration"];
    s4_retry -> s4_validators [label="re-validate"];

    s4e -> s4f;
    s4f -> s4f_stop [label="yes"];
    s4f -> s5      [label="no"];
    s4f_stop -> s5;

    s5 -> s5_writers [label="yes"];
    s5 -> s6        [label="no"];
    s5_writers -> s6;
}
```

The diagram is the index. The detailed prose below is the contract. Every diamond, every LOOP EXIT, every STOP, and every "WAIT for user approval" corresponds to specific instructions in the steps that follow — do not skip a node, do not reorder, do not exit the 4b–4d loop early.

## Invoke variables

- **`{{SCOPE}}`** — resolved once in Preflight from the user's invocation message. One of:
  - a single path validated against the project root (e.g. `/backend/src`),
  - a comma-separated list of paths (files or directories — e.g. `/src/auth.ts,/src/billing/`),
  - the literal string `the whole project` when the user gives no scope argument.

  `{{SCOPE}}` is the *only* source of truth for what the user wants tested. Project-level scope documents are informational context — they do not override `{{SCOPE}}` and they are not a filter that suppresses test recommendations. Resolve it once in Preflight and pass it verbatim into the `test-analyst` spawn in Step 2. Lifetime: whole run.

## Orchestrator Rules

The generic orchestrator rules — you delegate all code reading/writing/test execution to subagents, run steps in numeric order, wait for every spawned agent, and surface any human tickets — are in `${CLAUDE_PLUGIN_ROOT}/references/orchestrator-contract.md`. write-tests adds one run-specific rule on top of that contract:

- You **MUST NOT** flip `- [x]` checkmarks in `.qa/test-plan.md` yourself — that is the test-validator's exclusive job. The orchestrator's **only** allowed write to `.qa/test-plan.md` is `- [~] — skipped: <reason>` for items whose test-writer never reached green after 3 attempts, and `- [~] — suite-fail: <reason>` for items the test-refactorer could not bring green.

---

## Preflight

- [ ] Read `.qa/knowledge/toolchain/index.md`. Does it exist with "Status: OK" or "Status: PARTIAL"?
  - No → tell user: "Run qa onboarding first." → STOP.
- [ ] Read `.qa/knowledge/testing/index.md`. Does it have content beyond a heading?
  - No → warn user: "Testing knowledge is empty — run qa onboarding first." → STOP.
- [ ] Do `.qa/scripts/test.sh` and `.qa/scripts/build.sh` exist?
  - No → tell user: "Toolchain scripts missing. Run qa onboarding first." → STOP.
- [ ] Does `.qa/credo.md` exist?
  - No → tell user: "Test credo missing. Run qa onboarding first." → STOP.
- [ ] Search for `.qa/tickets/human-*.md`. Do any exist?
  - Yes → report them to user → STOP.
- [ ] Resolve `{{SCOPE}}` from the user's invocation message. It accepts three shapes:
  - **Single path** — e.g. `qa write-tests in /backend/src`. `{{SCOPE}}` is `/backend/src`. Validate the path exists.
  - **Comma-separated list of paths** — e.g. `qa write-tests in /src/auth.ts, /src/billing/`. `{{SCOPE}}` is the list. Validate every entry exists.
  - **Unset** — no scope argument. `{{SCOPE}}` becomes the literal string `the whole project`.

  Print back the resolved scope verbatim, e.g. *"The scope is /backend/src"* or *"The scope is the whole project"*. If any provided path does not exist → print *"The scope is not valid: <missing path>"* and STOP. `{{SCOPE}}` is authoritative — do not extend, narrow, or override it from any project-level scope document.

---

## Step 1 — Check existing test plan

- [ ] Read `.qa/test-plan.md`.
  - Does not exist → go to Step 2.
  - Exists with `- [ ]` items → go to Step 4.
  - Exists with test type headings but no `- [ ]` items → go to Step 3.
  - Exists, all items `- [x]` or `- [~]` → ask user: "Test plan is complete. Regenerate?" → wait for answer.

---

## Step 2 — Generate test plan

- [ ] Spawn the registered `test-analyst` plugin agent (`subagent_type: "test-analyst"`) once in foreground. The agent's instructions are its system prompt — pass only per-run context as the prompt.

Use this prompt template:

```
The scope is {{SCOPE}}

Analyze the scope above and write .qa/test-plan.md.
```

- [ ] Wait for the agent to finish. It writes `.qa/test-plan.md`.
- [ ] Read `.qa/test-plan.md`. Present summary to user.
- [ ] Tell user: "Review `.qa/test-plan.md` — edit risks, test types, priorities. Tell me when ready."
- [ ] WAIT for user approval.
- [ ] Re-read `.qa/test-plan.md` (user may have edited it).

---

## Step 3 — Design test cases

- [ ] Read `.qa/test-plan.md`. List all test type sections under "Recommended Test Types".
- [ ] For each test type section, extract: heading (e.g. "Unit Tests"), the "Target areas" value, the "What to verify" value, the "Addresses risks" value.
- [ ] Spawn one registered `test-designer` plugin agent (`subagent_type: "test-designer"`) per test type, all in **PARALLEL**.

Use this prompt template for each agent:

```
Test type: {{TEST_TYPE}}
Target areas: {{TARGET_AREAS}}
What to verify: {{WHAT_TO_VERIFY}}
Risks addressed: {{RISKS_ADDRESSED}}
```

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
- [ ] For EACH listed item, spawn exactly one registered `test-writer` plugin agent (`subagent_type: "test-writer"`). Spawn all N agents in **PARALLEL**.

  Use this prompt template for each writer:

  ```
  Test plan item: {{TEST_PLAN_ITEM}}
  Test command: {{TEST_COMMAND}}
  ```

  - `{{TEST_PLAN_ITEM}}` ← that item's text only (one checkbox line)
  - `{{TEST_COMMAND}}` ← `.qa/scripts/test.sh`

- [ ] Wait for ALL N writer agents to finish.
- [ ] For each writer that completed with a green test, spawn one registered `test-validator` plugin agent (`subagent_type: "test-validator"`) in **PARALLEL**.

  Use this prompt template for each validator:

  ```
  Test file: {{TEST_FILE}}
  Test plan item: {{TEST_PLAN_ITEM}}
  ```

  - `{{TEST_FILE}}` ← file path reported by the writer
  - `{{TEST_PLAN_ITEM}}` ← the same plan item passed to the writer

- [ ] Wait for ALL validator agents to finish.
- [ ] For each **fail** verdict: re-spawn a `test-writer` with the validator's feedback appended to `{{TEST_PLAN_ITEM}}`. Re-validate after.
- [ ] For each **reject** verdict: the validator already marked the item `- [~] — rejected` in the plan and deleted the test file. Nothing further.
- [ ] For writers that failed after 3 attempts (never got green): the orchestrator writes `- [~] — skipped: <reason>` to that item in `.qa/test-plan.md`. This is the ONLY case where the orchestrator writes `- [~] — skipped` to the plan.
- [ ] Loop back.

The validator updates checkmarks (`- [x]` and `- [~] — rejected`). The orchestrator only marks `- [~] — skipped` for writers that never got green. Never mark `- [x]` yourself.

Do not exit this loop early. Do not report to the user mid-loop. Do not move to 4e until every `- [ ]` item is either `- [x]` or `- [~]`.

**4e — Refactor and validate full suite**

- [ ] Collect all test file paths from `- [x]` items in `.qa/test-plan.md`.
- [ ] Spawn the registered `test-refactorer` plugin agent (`subagent_type: "test-refactorer"`) exactly once.

  Use this prompt template:

  ```
  Test command: {{TEST_COMMAND}}
  Test files:
  {{TEST_FILES}}
  ```

  - `{{TEST_COMMAND}}` ← `.qa/scripts/test.sh`
  - `{{TEST_FILES}}` ← newline-separated list of all green test file paths

- [ ] Wait for the agent to finish.
- [ ] If the agent reports failures it could not fix: the orchestrator writes `- [~] — suite-fail: <reason>` to those items in `.qa/test-plan.md`.

**4f — Shut down infrastructure**

- [ ] If infrastructure was started in 4a:
  - Check if `.qa/scripts/infra-stop.sh` exists → run it.
  - Does not exist → skip (warn user in report).
- [ ] If no infrastructure was started → skip.

---

## Step 5 — Tech-writer tickets

- [ ] Search for `.qa/tickets/tw-*.md`.
  - Found → spawn the registered `tech-writer` plugin agent (`subagent_type: "tech-writer"`) once per ticket, passing the **ticket file's contents** as the prompt (no template substitution; the agent reads the ticket from the prompt).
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
