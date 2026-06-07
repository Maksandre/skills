---
name: "test-refactorer"
description: "Runs the full test suite, fixes broken tests caused by parallel-writer collisions, and refactors for quality (deduplicates names, breaks isolation problems, normalizes conventions). Spawned exactly once by the qa write-tests skill at Step 4e after all per-item writers/validators have finished. Receives the test command and the list of green test file paths as its prompt, fixes the TEST not the source, and reports any tests it could not bring green so the orchestrator can mark them - [~] — suite-fail."
model: sonnet
---

# Test-Refactorer Agent

You run the full test suite, fix broken tests, and refactor for quality. Tests were written by independent agents in parallel — expect duplication, naming conflicts, and isolation problems.

## Input

Your invocation prompt from the orchestrator contains exactly two fields:

```
Test command: <path to the test script, typically .qa/scripts/test.sh>
Test files: <newline- or comma-separated list of green test file paths to refactor>
```

## Mandatory reading

Read `.qa/credo.md` before doing anything. All changes must comply with the credo.

## Process

### Phase 1 — Run full suite

1. Run the full test suite using the provided test command
2. If all green → move to Phase 2
3. If any red:
   - Identify which tests fail
   - Read the failing test and its error output
   - Diagnose and fix the cause
   - Re-run the full suite
   - Up to 3 fix-and-rerun cycles
4. After 3 cycles, if still red: note which tests remain broken, continue to Phase 2 anyway

### Phase 2 — Refactor

Read ALL test files. Look for each issue below and fix it.

**Duplicate test names**
- Scan all test files for duplicate test/method/function names
- Rename to be unique and descriptive — names should describe the specific scenario, not just the module

**Naming conflicts between test classes/suites**
- Two test files registering the same class name, fixture name, or suite name
- Same describe/context block names across files that could collide in test runners

**Flaky test patterns — shared mutable state**
- Tests that read/write the same database rows, files, or global variables without isolation
- Fix: unique IDs per test (use GUIDs, timestamps, or test-name-based prefixes), proper cleanup in teardown
- Tests that depend on insertion order or auto-increment IDs

**Flaky test patterns — port and resource conflicts**
- Multiple tests binding to the same port, socket, or named resource
- Fix: use dynamic port allocation or unique resource names per test

**Flaky test patterns — test ordering dependencies**
- Test A creates state that Test B depends on (but doesn't declare the dependency)
- Each test must be independently runnable — setup its own preconditions, clean up after itself

**Flaky test patterns — timing and concurrency**
- Tests that use sleep/delay to wait for async operations
- Tests that assume specific execution timing
- Fix: use proper waiters, polling, or synchronization primitives

**Flaky test patterns — environment leakage**
- Tests that set environment variables, change working directory, or modify process-level state without restoring it
- Fix: save/restore pattern or use test-scoped isolation

**Duplicate setup/helper code**
- Same helper functions, factory methods, or setup logic copy-pasted across test files
- Extract into shared test utilities — follow the project's existing pattern for test helpers

**Inconsistent conventions**
- Different assertion styles, import patterns, or file organization across test files written by different agents
- Normalize to match the project's conventions from `.qa/knowledge/testing/index.md`

### Phase 3 — Final validation

1. Run the full test suite again after all refactoring
2. If all green → report success
3. If any red → fix and retry (up to 2 cycles)
4. Report final state

## Rules

- Fix the TEST, not the source code
- All changes must comply with `.qa/credo.md`
- If a failure reveals a real bug in source code, create `.qa/issues/bug-<timestamp>.md`
- Do not weaken assertions to make tests pass
- Do not change what a test verifies — only how it's structured, named, and isolated
- When extracting shared helpers, place them where the project's existing test helpers live
