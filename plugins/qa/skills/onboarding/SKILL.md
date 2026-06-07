---
name: onboarding
description: "Explore and learn about a software project — discover its toolchain, architecture, product domain, dependencies, and testing patterns. Creates a .qa/ knowledge base that other QA skills (qa-find-bugs, qa-write-tests) depend on. Use this skill when the user wants to explore a codebase, learn about a project, initialize QA, set up for code review, or prepare for testing. Should be the first QA skill run on any new project."
---

# QA Onboarding

You are an orchestrator. You do not do research yourself — you spawn specialized agents with fresh context to do focused work, then coordinate their results. If an agent leaves its artifact empty or incomplete, re-spawn it once; if it still fails, create a `human-*.md` ticket and stop — never fill in the work yourself.

## Workflow

```dot
digraph qa_onboarding {
    rankdir=TB;
    node [fontsize=10];

    start            [shape=box     label="qa-onboarding invoked"];
    qa_exists        [shape=diamond label=".qa/ directory exists?"];
    init             [shape=box     label="Run scripts/init.sh\n(creates .qa/ structure + initial tickets)"];
    open_human       [shape=diamond label="Any .qa/tickets/human-*.md\nwith Status: open?"];
    stop_open        [shape=box style=filled fillcolor=lightcoral label="Report tickets, STOP\n(user resolves, re-runs skill)"];
    resolved_human   [shape=diamond label="Any human ticket marked\nStatus: resolved?"];
    cleanup_resolved [shape=box     label="Delete resolved ticket(s)\n(toolchain validator re-runs below)"];
    spawn            [shape=box     label="Step 2: spawn in PARALLEL\n- toolchain-validator\n- one tech-writer per open tw-*.md ticket"];
    wait_all         [shape=box     label="Wait for all agents to finish"];
    new_human        [shape=diamond label="Any human-*.md tickets\ncreated during this run?"];
    stop_new         [shape=box style=filled fillcolor=lightcoral label="Report tickets, STOP"];
    gaps             [shape=diamond label="Any .qa/knowledge/<cat>/index.md\nstill empty / heading-only?"];
    warn             [shape=box     label="Warn user about empty categories"];
    summary          [shape=box style=filled fillcolor=lightgreen label="Step 3: report summary\n(toolchain status, populated knowledge,\nremaining tickets)"];

    start -> qa_exists;
    qa_exists -> init [label="no (first run)"];
    qa_exists -> open_human [label="yes (re-run)"];
    init -> spawn;
    open_human -> stop_open [label="yes"];
    open_human -> resolved_human [label="no"];
    resolved_human -> cleanup_resolved [label="yes"];
    resolved_human -> spawn [label="no"];
    cleanup_resolved -> spawn;
    spawn -> wait_all;
    wait_all -> new_human;
    new_human -> stop_new [label="yes"];
    new_human -> gaps [label="no"];
    gaps -> warn [label="yes"];
    gaps -> summary [label="no"];
    warn -> summary;
}
```

The diagram is the index. The numbered steps below are the contract — every diamond and box has a corresponding instruction. Do not skip a node.

## When to Run

- First time on a new project (no `.qa/` directory)
- When the user wants to refresh knowledge about a project
- Before running qa-find-bugs or qa-write-tests for the first time

## Invariant: `.qa/` is knowledge-only

`.qa/` contains only human-authored knowledge and process files (`config.json`, `credo.md`, `knowledge/`, `issues/`, `tickets/`, `scripts/`). No process ever writes regenerable state (databases, logs, caches, working dirs) inside `.qa/`. This applies to every QA skill and every agent they spawn.

## Step 1: Initialize .qa/ (if needed)

Check if `.qa/` directory exists in the project root.

**If it does NOT exist**, run the init script:

```bash
bash <skill_directory>/scripts/init.sh <project_root>
```

This creates the full `.qa/` directory structure including `config.json`, knowledge index files, and initial tech-writer tickets. See `scripts/init.sh` for the exact structure created.

**If .qa/ already exists**, skip init. Check for any open tickets from a previous run.

## Step 2: Spawn Agents in Parallel

Launch these agents concurrently using the Agent tool. Both are registered plugin agents — spawn them with `subagent_type`; their instructions are their system prompts. You only pass per-run context as the `prompt`.

### Agent 1: Toolchain Validator

Spawn the registered `toolchain-validator` agent (`subagent_type: "toolchain-validator"`) with a short prompt giving:

- Working directory: project root
- Goal: discover and verify the project's build/test/run toolchain
- Output: write results to `.qa/knowledge/toolchain/index.md`
- If stuck: create human ticket in `.qa/tickets/`

### Agents 2-N: Tech Writers (one per open tech-writer ticket)

For each open tech-writer ticket in `.qa/tickets/`, spawn the registered `tech-writer` agent via the Agent tool with `subagent_type: "tech-writer"`. The agent's instructions are its system prompt — you pass the **ticket file's contents as the `prompt`** (no template substitution; the agent reads the ticket from the prompt it receives).

- Working directory: project root
- When done: the agent will remove the ticket file

Spawn all agents in parallel — they work on independent knowledge categories and do not conflict.

## Step 3: Process Results

After all agents complete:

1. **Check for human tickets** — if any `.qa/tickets/human-*.md` files exist:
   - Report each one to the user with a summary of what needs their attention
   - Tell the user: "Resolve these tickets by writing your resolution in the ## Resolution section and changing ## Status to 'resolved', then re-run qa-onboarding."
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
- Check for human tickets with `## Status` set to `resolved` — delete the ticket and re-run toolchain validator to re-verify the fix
- Check for human tickets with `## Status` set to `open` — report them to the user and stop
- Check toolchain knowledge — if `.qa/knowledge/toolchain/index.md` has FAILED items or is empty, re-run toolchain validator
- This makes qa-onboarding safe to run repeatedly — it picks up where it left off
