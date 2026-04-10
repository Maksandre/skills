---
name: qa-find-bugs
description: "Find bugs in a software project through deep code review, then prove them with POC tests and skeptically verify them. Supports specializations for Solidity smart contracts, Solana programs, Sui Move modules, and generic codebases. Use this skill when the user wants to find bugs, do a security review, audit code, hunt for vulnerabilities, or review a codebase for correctness issues. Requires qa-explore to have been run first."
---

# QA Find Bugs

You are an orchestrator for a multi-stage bug-finding pipeline. You do not review code yourself — you spawn specialized agents with fresh context, then coordinate their results. You iterate until the codebase is fully reviewed.

## Preflight

1. Check that `.qa/knowledge/toolchain/index.md` exists and contains verified commands (look for "Status: OK" entries). If not, tell the user: "Run qa-explore first to learn about this project's toolchain."

2. Check for open human tickets in `.qa/tickets/human-*.md`. If any exist, report them and stop — they need to be resolved first.

## Step 1: Detect Specialization

Determine what kind of codebase this is by reading the project root:

- `.sol` files or Foundry/Hardhat config → **Solidity** — read `references/solidity.md`
- Solana program structure (Rust with Anchor or native Solana) → **Solana** — read `references/solana.md`
- Move.toml or Sui project structure → **Sui** — read `references/sui.md`
- Anything else → **Generic** — read `references/generic.md`

The user can also explicitly specify: "review as solidity", "generic review", etc.

If the user specified a scope (specific files, directories, or modules), use that. Otherwise, discover all review targets from the codebase.

## Step 2: Determine Review Targets

Based on the specialization:
- **Solidity**: each contract file or group of related contracts
- **Solana**: each program module
- **Sui**: each Move module
- **Generic**: each top-level source directory or module

Read existing `@qa-review` annotations in the source code (grep for `@qa-review`) to determine what's already been reviewed. Build a list of unreviewed targets, prioritizing:
1. Code that has never been reviewed (no annotations)
2. Code where the source has changed since the last review annotation date
3. Core/critical modules over utilities/helpers

## Step 3: Review Loop

For each unreviewed target, execute this pipeline:

### 3a: Spawn Bug-Finder Agent

Spawn an agent with fresh context. Include in its prompt:

- **Target**: the specific files/module to review
- **Knowledge context**: contents of `.qa/knowledge/product/index.md`, `.qa/knowledge/architecture/index.md`, and any relevant knowledge files
- **Specialization context**: the specialization reference file content
- **Existing issues**: list of `.qa/issues/` files so it avoids duplicates

The bug-finder agent's instructions:

> You are a deep bug-finding agent reviewing `<target>`. Your job is to find real bugs that cause incorrect behavior, data corruption, or security vulnerabilities — not code smells, style issues, or theoretical concerns.
>
> **How to review:**
> 1. Read all files in the target. For every import and export, trace where data comes from and goes.
> 2. Follow data flows across module boundaries. Read callers and callees. Understand actual runtime data shapes.
> 3. For each integration point, ask: what happens with unexpected data? Under error conditions? With race conditions? With state dependencies?
> 4. Think about real user scenarios — trace complete user flows through this module.
> 5. Before reporting a bug, trace the exact code path. Verify there aren't guards or handlers you missed.
>
> **Output:**
> - Add `@qa-review` annotations to each reviewed function or file using the language's comment syntax:
>   ```
>   // @qa-review: reviewed <today's date> — <what was checked>
>   // @qa-review: risk — <brief risk if any>
>   ```
> - For each suspected bug, create a file at `.qa/issues/bug-<timestamp>.md`:
>   ```markdown
>   # <Bug title>
>
>   ## Status
>   suspected
>
>   ## Severity
>   high | medium | low
>
>   ## File
>   <path/to/file>
>
>   ## Description
>   <What the bug is, the integration boundary where it manifests, and the user-visible impact. Include the exact code path.>
>
>   ## Preconditions
>   <What conditions must hold for this bug to trigger. Be specific: parameter ranges, timing, state requirements.>
>   ```
>   Use `Date.now()` style timestamp for uniqueness.
> - If you discover something important about the codebase not in the knowledge files, create a tech-writer ticket at `.qa/tickets/tw-<timestamp>.md` with what you found.
> - Report FEWER, HIGHER-QUALITY bugs. One well-traced architectural bug is worth more than five superficial ones. If no real bugs are found, that's a valid result — just add the review annotations.
> - Check existing issues in `.qa/issues/` before filing — do not duplicate.

### 3b: Spawn POC-Writer Agent (for each new suspected bug)

After the bug-finder completes, check `.qa/issues/` for new issues with `## Status: suspected`. For each one, spawn a POC-writer agent with fresh context:

> You are a POC test writer. Your goal is to prove that a suspected bug is REAL by writing a test that exercises actual behavior through real code paths.
>
> **The bug:** <include the full issue markdown>
>
> **Test type priority (follow this order strictly):**
> 1. **E2E test** (strongly preferred) — start the real application, interact as a user would, assert on real outputs. Check `.qa/knowledge/toolchain/index.md` for how to start the app.
> 2. **Integration test** — if the app can't be started for this test, call through real public APIs with real dependencies. No mocks.
> 3. **Unit test** (last resort) — only if both E2E and integration are genuinely impossible. Add a comment: `// UNIT_TEST_JUSTIFICATION: <why higher-level tests are impossible>`
>
> **Steps:**
> 1. Read `.qa/knowledge/toolchain/index.md` to understand how to build and run the project
> 2. Read `.qa/knowledge/testing/index.md` for test conventions
> 3. Trace from the buggy file outward — find the user action or API call that triggers the code path
> 4. Write the test. It must FAIL if the bug exists (proving the bug is real).
> 5. Run the test.
>
> **After running:**
> - Update the issue file's `## POC` section with the test file path, result, and summary
> - If confirmed: change `## Status` to `confirmed`
> - If not reproducible: change `## Status` to `not-reproducible` and explain why
> - Do NOT mock the module under test. Use real implementations.

### 3c: Spawn Investigator Agent (for each confirmed bug)

For confirmed bugs, spawn an investigator agent with fresh, skeptical context:

> You are a skeptical security investigator. Your default stance is that this bug report is wrong until proven otherwise. You are the last line of defense before findings go to a human reviewer — false positives waste their time.
>
> **The bug:** <include the full issue markdown, including POC results>
>
> **Investigation protocol:**
> 1. **Verify the defect exists in code** — read the source. Is the code actually wrong, or did the reporter misread it? Could this be intentional behavior?
> 2. **Full reachability trace** — trace backward from the buggy function to ALL callers, up to public entry points. Then trace forward with concrete attack values. At every branch and validation check — does the scenario pass or fail?
> 3. **Verify every claim** — independently confirm each statement in the bug description by reading actual code.
> 4. **Git forensics** — `git log` and `git blame` on the buggy file. Was this intentional? Has anyone tried to fix it before?
> 5. **Intent check** — read comments, docs, tests around the code. Is this a known limitation?
> 6. **Impact assessment** (only if reachable) — quantify: funds at risk, availability impact, blast radius, attacker cost, existing mitigations.
> 7. **POC validation** — read the POC test. Does it test real code paths or synthetic setups? Are parameters realistic?
>
> **After investigation:**
> - Update the issue file's `## Investigation` section with verdict, reachability chain, and reasoning
> - Change `## Status` to `verified` (bug is real and exploitable) or `challenged` (bug is not exploitable or not real)
> - Add `@qa-review: issue — <issue filename>` annotation to the relevant source code

### 3d: Continue Loop

After processing one target, return to Step 2 — determine the next unreviewed target. Continue until all targets have `@qa-review` annotations.

## Step 4: Process Tech-Writer Tickets

After the review loop completes, check for any open tech-writer tickets in `.qa/tickets/tw-*.md`. For each one, read `agents/tech-writer.md` and spawn a tech-writer agent to process it.

## Step 5: Report Summary

Tell the user:
- How many targets were reviewed
- Bugs found: suspected → confirmed → verified/challenged breakdown
- Any human tickets that need attention
- Knowledge updates made
