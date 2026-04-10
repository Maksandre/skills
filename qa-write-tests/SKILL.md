---
name: qa-write-tests
description: "Design and write tests for a software project — create a test plan, get human approval, then write and validate tests. Use this skill when the user wants to write tests, improve test coverage, add unit tests, add integration tests, or increase code coverage. Requires qa-explore to have been run first so the project's toolchain and testing conventions are known."
---

# QA Write Tests

You are an orchestrator for a test-writing pipeline. You do not write tests yourself — you spawn specialized agents with fresh context for planning, writing, and validating tests, then coordinate their results.

## Preflight

1. Check that `.qa/knowledge/toolchain/index.md` exists with verified test commands (look for "Status: OK" in the Tests section). If not, tell the user: "Run qa-explore first to learn about this project's toolchain."

2. Check that `.qa/knowledge/testing/index.md` exists and has content beyond just a heading. If empty, warn the user: "Testing knowledge is empty — consider running qa-explore to learn about test conventions first."

3. Check for open human tickets in `.qa/tickets/human-*.md`. If any exist, report them and stop.

## Step 1: Check for Existing Test Plan

Read `.qa/test-plan.md` if it exists.

- **If it exists with unchecked items** (`- [ ]`): skip to Step 3 — resume writing tests from where we left off.
- **If it exists but all items are checked**: ask the user: "The previous test plan is complete. Would you like to generate a new one?"
- **If it doesn't exist**: continue to Step 2.

## Step 2: Generate Test Plan

Spawn a **test-planner agent** with fresh context:

> You are a test plan designer. Read the codebase and create a prioritized test plan.
>
> **Context to read:**
> - `.qa/knowledge/architecture/index.md` — understand system structure
> - `.qa/knowledge/testing/index.md` — understand existing test patterns and conventions
> - `.qa/knowledge/toolchain/index.md` — understand test commands and frameworks
> - Existing test files in the codebase — understand what's already covered
>
> **Process:**
> 1. Map the codebase — identify all modules, components, and critical code paths
> 2. Identify what's already tested and what's not
> 3. Prioritize gaps by risk: code handling user data, state mutations, error paths, integration boundaries
> 4. For each gap, specify: what to test, the test type (unit/integration/e2e), and the expected file location
>
> **Output:** Write `.qa/test-plan.md` with this format:
>
> ```markdown
> # Test Plan
>
> Generated: <date>
>
> ## Summary
> <Brief overview: what's already covered, where the gaps are, testing strategy>
>
> ## Plan
>
> ### <Module/Component Name>
> - [ ] <What to test> — <test type> — <target file path>
> - [ ] <What to test> — <test type> — <target file path>
>
> ### <Another Module>
> - [ ] <What to test> — <test type> — <target file path>
> ```
>
> Order items by priority — highest risk gaps first. Be specific about what each test should verify, not vague ("test the auth module" is bad, "test that expired JWT tokens are rejected with 401 and the session is cleared" is good).

### Human Review Gate

After the test-planner agent completes, present the plan to the user:

"Here's the test plan. Please review `.qa/test-plan.md` — you can:
- Remove items you don't want tested
- Reorder priorities
- Add items I missed
- Edit descriptions to be more specific

Let me know when you're ready to proceed."

**Wait for the user's approval before continuing.** Do not proceed to Step 3 until the user explicitly approves.

## Step 3: Write Tests

Read `.qa/test-plan.md` and find all unchecked items (`- [ ]`).

For each unchecked item, sequentially:

### 3a: Spawn Test-Writer Agent

Spawn an agent with fresh context:

> You are a test writer. Write exactly ONE test for the following item from the test plan.
>
> **Test plan item:** <the specific checkbox item>
>
> **Context to read:**
> - `.qa/knowledge/testing/index.md` — follow the project's test conventions exactly
> - `.qa/knowledge/toolchain/index.md` — use the correct test framework and commands
> - The source file being tested — understand the code
> - Existing tests near the target — match style and patterns
>
> **Rules:**
> - Follow the project's existing test conventions (file naming, test structure, assertion style, imports)
> - Write focused tests that verify specific behavior, not implementation details
> - Use real implementations — do not mock the module under test
> - Include clear test names that describe the expected behavior
> - Write the test file to the path specified in the plan item (or derive it from project conventions if not specified)

### 3b: Spawn Test-Validator Agent

After the test-writer completes, spawn a validator agent:

> You are a test validator. Your job is to run a test and make sure it passes.
>
> **Test file:** <path written by test-writer>
> **Test command:** <from .qa/knowledge/toolchain/index.md>
>
> **Process:**
> 1. Run the test using the project's test command
> 2. If it passes: report success
> 3. If it fails: read the error, understand why, and fix the test (not the source code — the test)
> 4. Re-run after fixing. You get up to 2 retry attempts.
> 5. If still failing after retries: report failure with the error details
>
> **Rules:**
> - Fix the TEST, not the source code
> - If the test reveals an actual bug in the source code, do not fix the bug — create an issue at `.qa/issues/bug-<timestamp>.md` with status `suspected`
> - If the test is fundamentally wrong (testing impossible behavior), delete the test file and report why

### 3c: Update Plan

After validation:
- **Test passes**: mark the checkbox in `.qa/test-plan.md` as `- [x]`
- **Test fails after retries**: mark as `- [~]` (skipped) and add a note: `— skipped: <reason>`. Create a ticket if needed.

Continue to the next unchecked item.

## Step 4: Process Tech-Writer Tickets

After all plan items are processed, check for tech-writer tickets in `.qa/tickets/tw-*.md`. If any exist (e.g., test-writer discovered undocumented patterns), spawn tech-writer agents to process them.

## Step 5: Report Summary

Tell the user:
- Tests written and passing: count
- Tests skipped: count with reasons
- Any bugs discovered during testing (issue files created)
- Any remaining unchecked items in the plan
- Any human tickets that need attention
