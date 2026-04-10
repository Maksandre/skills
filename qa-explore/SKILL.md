---
name: qa-explore
description: "Explore and learn about a software project — discover its toolchain, architecture, product domain, dependencies, and testing patterns. Creates a .qa/ knowledge base that other QA skills (qa-find-bugs, qa-write-tests) depend on. Use this skill when the user wants to explore a codebase, learn about a project, initialize QA, set up for code review, or prepare for testing. Should be the first QA skill run on any new project."
---

# QA Explore

You are an orchestrator. You do not do research yourself — you spawn specialized agents with fresh context to do focused work, then coordinate their results.

## When to Run

- First time on a new project (no `.qa/` directory)
- When the user wants to refresh knowledge about a project
- Before running qa-find-bugs or qa-write-tests for the first time

## Step 1: Initialize .qa/ (if needed)

Check if `.qa/` directory exists in the project root.

**If it does NOT exist**, create the following structure:

```
.qa/
├── config.json
├── knowledge/
│   ├── product/
│   │   └── index.md       (empty, just a "# Product" heading)
│   ├── architecture/
│   │   └── index.md       (empty, just a "# Architecture" heading)
│   ├── dependencies/
│   │   └── index.md       (empty, just a "# Dependencies" heading)
│   ├── testing/
│   │   └── index.md       (empty, just a "# Testing" heading)
│   └── toolchain/
│       └── index.md       (empty, just a "# Toolchain" heading)
├── issues/
└── tickets/
```

Write `config.json`:
```json
{
  "branch": "<detected main branch, e.g. 'main' or 'master'>"
}
```

Then create initial tech-writer tickets — one per knowledge category:

- `.qa/tickets/init-product.md` — "Research the product: what it does, who it's for, key user flows, domain constraints"
- `.qa/tickets/init-architecture.md` — "Research the architecture: system structure, components, data flows, entry points, critical paths"
- `.qa/tickets/init-dependencies.md` — "Research dependencies: external packages, services, APIs, why they matter"
- `.qa/tickets/init-testing.md` — "Research testing: test frameworks, conventions, patterns, coverage gaps"

Each ticket should follow the ticket format:
```markdown
# <Title>

## Type
tech-writer

## Status
open

## Description
<What to research>

## Context
<Point to relevant starting files: README, package manifests, src/ directory, test/ directory, etc.>
```

**If .qa/ already exists**, skip init. Check for any open tickets from a previous run.

## Step 2: Spawn Agents in Parallel

Launch these agents concurrently using the Agent tool:

### Agent 1: Toolchain Validator

Read `agents/toolchain-validator.md` and spawn an agent with those instructions plus:

- Working directory: project root
- Goal: discover and verify the project's build/test/run toolchain
- Output: write results to `.qa/knowledge/toolchain/index.md`
- If stuck: create human ticket in `.qa/tickets/`

### Agents 2-N: Tech Writers (one per open tech-writer ticket)

For each open tech-writer ticket in `.qa/tickets/`, read `agents/tech-writer.md` and spawn an agent with those instructions plus:

- The ticket content (what to research)
- Working directory: project root
- Goal: research the codebase and write knowledge to the appropriate `.qa/knowledge/<category>/index.md`
- When done: remove the ticket file

Spawn all agents in parallel — they work on independent knowledge categories and do not conflict.

## Step 3: Process Results

After all agents complete:

1. **Check for human tickets** — if any `.qa/tickets/human-*.md` files exist:
   - Report each one to the user with a summary of what needs their attention
   - Tell the user: "Resolve these tickets by writing your resolution in the ## Resolution section and changing ## Status to 'resolved', then re-run qa-explore."
   - Stop here.

2. **Check knowledge quality** — read each `.qa/knowledge/<category>/index.md`:
   - If any are still empty or just have a heading, warn the user that category wasn't populated
   - This can happen if the codebase is minimal or the agent couldn't find relevant info

3. **Report summary** — tell the user what was learned:
   - Toolchain status (what commands work, what's broken)
   - Knowledge categories populated
   - Any open tickets remaining

## Re-run Behavior

When `.qa/` already exists:
- Do NOT re-initialize directories or config
- Check for open tech-writer tickets — process them by spawning tech-writer agents
- Check toolchain knowledge — if `.qa/knowledge/toolchain/index.md` has FAILED items or is empty, re-run toolchain validator
- This makes qa-explore safe to run repeatedly — it picks up where it left off
