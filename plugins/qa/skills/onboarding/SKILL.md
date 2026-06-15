---
name: onboarding
description: "Use this first before other QA work, or to initialize/refresh the .qa/ knowledge base - triggers like 'set up QA', 'onboard this repo', 're-onboard', or 'prepare for find-bugs / write-tests'. First run discovers and verifies the toolchain, architecture, domain, dependencies, and testing patterns; re-runs update only what changed since the last onboarding. Not for generic 'explain this codebase' requests."
---

# QA Onboarding

You are an orchestrator. You do not do research yourself — you spawn specialized agents with fresh context to do focused work, then coordinate their results. The rules that bind you — re-spawn an agent once if it returns an empty/incomplete artifact, then file a `human-*.md` ticket and **STOP** rather than filling in the work yourself, and keep the `.qa/` invariant — are the shared QA orchestrator contract in `../../references/orchestrator-contract.md` (at the qa plugin root). Read it once before you begin.

The skill has two modes, selected by one check: **`.qa/` does not exist → FULL onboarding** (first run); **`.qa/` exists → RE-ONBOARDING** (the user switched branches, pulled, or the tree moved on — reconcile, don't rebuild).

## Workflow

```dot
digraph qa_onboarding {
    rankdir=TB;
    node [fontsize=10];

    start            [shape=box     label="qa-onboarding invoked"];
    qa_exists        [shape=diamond label=".qa/ directory exists?"];

    // ---- FULL onboarding (first run) ----
    init             [shape=box     label="F1: run scripts/init.sh\n(creates .qa/ structure + init-* tickets)"];
    spawn_full       [shape=box     label="F2: spawn in PARALLEL\n- toolchain-validator\n- one tech-writer per init-*.md ticket"];

    // ---- RE-ONBOARDING ----
    open_human       [shape=diamond label="Any .qa/tickets/human-*.md\nwith Status: open?"];
    stop_open        [shape=box style=filled fillcolor=lightcoral label="Report tickets, STOP\n(user resolves, re-runs skill)"];
    resolved_human   [shape=diamond label="Any human ticket marked\nStatus: resolved?"];
    cleanup_resolved [shape=box     label="Delete resolved ticket(s)"];
    snap_exists      [shape=diamond label=".qa/annotations-snapshots/\nany snapshot exists?"];
    ask_migrate      [shape=box     label="R2: ASK the user:\napply prior annotations to this tree?"];
    do_migrate       [shape=diamond label="user said yes?"];
    migrate          [shape=box     label="Run the qa-migrate-annotations\nworkflow (migrate.sh + AI drop triage)"];
    delta            [shape=box     label="R3: run scripts/delta.sh\n(classifies baseline..HEAD, writes delta-* tickets)"];
    has_work         [shape=diamond label="delta tickets created,\nor leftover init-*/delta-* tickets,\nor toolchain FAILED?"];
    up_to_date       [shape=box style=filled fillcolor=lightgreen label="Record baseline, report\n'knowledge base up to date'"];
    spawn_delta      [shape=box     label="R4: spawn in PARALLEL\n- toolchain-validator (always)\n- one tech-writer per open\n  init-*/delta-*.md ticket"];

    // ---- shared tail ----
    wait_all         [shape=box     label="Wait for all agents to finish"];
    new_human        [shape=diamond label="Any human-*.md tickets\ncreated during this run?"];
    stop_new         [shape=box style=filled fillcolor=lightcoral label="Record baseline,\nreport tickets, STOP"];
    gaps             [shape=diamond label="Any .qa/knowledge/<cat>/index.md\nstill empty / heading-only?"];
    warn             [shape=box     label="Warn user about empty categories"];
    record           [shape=box     label="Run scripts/delta.sh --record\n(baseline = current HEAD)"];
    summary          [shape=box style=filled fillcolor=lightgreen label="Report summary\n(migration result, toolchain status,\nknowledge updated, remaining tickets)"];

    start -> qa_exists;
    qa_exists -> init [label="no — FULL"];
    qa_exists -> open_human [label="yes — RE-ONBOARDING"];

    init -> spawn_full -> wait_all;

    open_human -> stop_open [label="yes"];
    open_human -> resolved_human [label="no"];
    resolved_human -> cleanup_resolved [label="yes"];
    resolved_human -> snap_exists [label="no"];
    cleanup_resolved -> snap_exists;
    snap_exists -> ask_migrate [label="yes"];
    snap_exists -> delta [label="no — nothing to migrate"];
    ask_migrate -> do_migrate;
    do_migrate -> migrate [label="yes"];
    do_migrate -> delta [label="no"];
    migrate -> delta;
    delta -> has_work;
    has_work -> up_to_date [label="no"];
    has_work -> spawn_delta [label="yes"];
    spawn_delta -> wait_all;

    wait_all -> new_human;
    new_human -> stop_new [label="yes"];
    new_human -> gaps [label="no"];
    gaps -> warn [label="yes"];
    gaps -> record [label="no"];
    warn -> record;
    record -> summary;
}
```

The diagram is the index. The numbered steps below are the contract — every diamond and box has a corresponding instruction. Do not skip a node.

## When to Run

- First time on a new project (no `.qa/` directory) → FULL
- After `git checkout` / `git pull` / `git rebase` / `git merge`, or when the tree has new commits since the last onboarding → RE-ONBOARDING
- When the user wants to refresh knowledge about a project → RE-ONBOARDING
- Before running qa-find-bugs or qa-write-tests for the first time → FULL

## Invariant: `.qa/` is knowledge-only

`.qa/` holds only human-authored knowledge and process files — never regenerable state (databases, logs, caches, working dirs). The full statement is in the shared `../../references/orchestrator-contract.md`. This applies to every QA skill and every agent they spawn. (`config.json`'s `last_onboarded_head` and `.qa/annotations-snapshots/` are the two sanctioned process-state exceptions; both are owned by scripts, never edited by hand.)

---

## FULL onboarding (no `.qa/`)

### Step F1: Initialize .qa/

```bash
bash <skill_directory>/scripts/init.sh <project_root>
```

This creates the full `.qa/` directory structure including `config.json` (with `last_onboarded_head` set to the current HEAD — the baseline for future re-onboarding), knowledge index files, and initial tech-writer tickets. See `scripts/init.sh` for the exact structure created.

### Step F2: Spawn Agents in Parallel

Launch these agents concurrently using the Agent tool. Both are registered plugin agents — spawn them with `subagent_type`; their instructions are their system prompts. You only pass per-run context as the `prompt`.

**Agent 1: Toolchain Validator** — spawn the registered `toolchain-validator` agent (`subagent_type: "toolchain-validator"`) with a short prompt giving:

- Working directory: project root
- Goal: discover and verify the project's build/test/run toolchain
- Output: write results to `.qa/knowledge/toolchain/index.md`
- If stuck: create human ticket in `.qa/tickets/`

**Agents 2-N: Tech Writers** — for each open tech-writer ticket (`init-*.md`) in `.qa/tickets/`, spawn the registered `tech-writer` agent (`subagent_type: "tech-writer"`) with the **ticket file's contents as the `prompt`** (no template substitution). The agent removes the ticket file when done.

Spawn all agents in parallel — they work on independent knowledge categories and do not conflict.

Then continue at **Shared tail** below.

---

## RE-ONBOARDING (`.qa/` exists)

### Step R1: Ticket gate

- Any `.qa/tickets/human-*.md` with `## Status` set to `open` → report each to the user, tell them to resolve (write the resolution in `## Resolution`, set status to `resolved`) and re-run, then **STOP**.
- Any human ticket marked `resolved` → delete it; the toolchain validator re-verifies the fix in Step R4.

### Step R2: Ask about annotation migration

Check whether any snapshot exists under `.qa/annotations-snapshots/` (run `../migrate-annotations/scripts/list.sh` — it prints `no snapshots found` when the store is empty).

- **None** → there are no prior annotations to migrate; skip silently to Step R3.
- **One or more** → a prior find-bugs run left `@qa-review` annotations that may not be in the current tree (e.g. they live on another branch). **Ask the user** with the AskUserQuestion tool:

  > Question: "A prior QA run left @qa-review annotation snapshots (<N> available, newest on branch `<branch>`). Apply them to the current tree?"
  > - **Apply (Recommended)** — pick a snapshot and re-place its annotations; drifted ones become `@qa-review-stale:`, unplaceable ones get AI triage
  > - **Skip** — leave the snapshots untouched; you can run qa-migrate-annotations later

  If the user picks **Apply**, run the **qa-migrate-annotations** workflow (`../migrate-annotations/SKILL.md`) — it lists the snapshots and asks which one to apply — and carry its result into your final report. If the user picks **Skip**, note it for the report and move on — do not delete or modify any snapshot.

Migration runs **before** delta detection so tech-writers and the toolchain validator see the reconciled tree. Migration never creates or refreshes a snapshot — snapshots are append-only and produced solely by qa-find-bugs.

### Step R3: Delta detection

From the project root:

```bash
<skill_directory>/scripts/delta.sh
```

The script reads `last_onboarded_head` from `.qa/config.json`, classifies `baseline..HEAD` changes into knowledge categories (product / architecture / dependencies / testing), writes one `delta-<category>.md` tech-writer ticket per affected category (with the commit log and file list baked in), and prints a summary block:

```
qa-onboarding delta
  baseline:         <sha | none — ...>
  head:             <sha>
  commits:          <n>
  files changed:    <n>
  pure renames:     <n> (excluded — migrate-annotations covers them)
  toolchain:        changed|unchanged|unknown
  tickets:          delta-architecture.md ... | none
```

Edge cases the summary tells you about:

- `baseline: none` — legacy config or no baseline recorded. No delta is computable; treat the knowledge base as current, just record the baseline (Shared tail) and say so in the report.
- `baseline: <sha> (not in this repository — history rewritten?)` — same handling as `none`, but warn the user that delta tracking restarts from this HEAD.

### Step R4: Decide and spawn

Work exists if **any** of:

- `delta.sh` created `delta-*.md` tickets,
- leftover `init-*.md` / `delta-*.md` tickets from an interrupted previous run are still open,
- `.qa/knowledge/toolchain/index.md` is empty or contains FAILED items.

**No work** → run `delta.sh --record`, then report: migration result (if Step R2 ran) and "knowledge base already up to date for `<HEAD short sha>`". Done.

**Work exists** → spawn in parallel:

- **toolchain-validator** — always on a re-onboarding with a non-empty delta, even if no build files changed: this is the "rebuild everything" guarantee. The validator re-runs the build/test/run commands recorded in `.qa/knowledge/toolchain/index.md`, fixes stale knowledge (changed scripts, renamed commands), and files a human ticket if the build is genuinely broken.
- **one tech-writer per open `init-*.md` / `delta-*.md` ticket** — ticket contents as the `prompt`, same contract as Step F2.

Then continue at **Shared tail**.

---

## Shared tail (both modes)

After all agents complete:

1. **Check for human tickets** — if any `.qa/tickets/human-*.md` files exist:
   - Run `scripts/delta.sh --record` first (open `delta-*` tickets persist and carry their own file lists, so recording the baseline loses nothing).
   - Report each ticket to the user with a summary of what needs their attention.
   - Tell the user: "Resolve these tickets by writing your resolution in the ## Resolution section and changing ## Status to 'resolved', then re-run qa-onboarding."
   - Stop here.

2. **Check knowledge quality** — read each `.qa/knowledge/<category>/index.md`:
   - If any are still empty or just have a heading, warn the user that category wasn't populated.
   - This can happen if the codebase is minimal or the agent couldn't find relevant info.

3. **Record the baseline** — from the project root:

   ```bash
   <skill_directory>/scripts/delta.sh --record
   ```

   This sets `last_onboarded_head` to the current HEAD so the next re-onboarding diffs from here. Every successful onboarding run ends with this.

4. **Report summary** — tell the user what happened:
   - Annotation migration result, if Step R2 ran (clean / stale / dropped counts and AI-triage verdicts — or "skipped by user")
   - Toolchain status (what commands work, what's broken)
   - Knowledge categories populated or updated (and from which delta — `<baseline short>..<HEAD short>`, N commits)
   - Any open tickets remaining

## Re-run safety

Re-onboarding is idempotent and resumable:

- Open `init-*` / `delta-*` tickets from an interrupted run are picked up by the next run's Step R4.
- `delta.sh` overwrites `delta-<category>.md` tickets rather than duplicating them; a re-run after new commits regenerates them against the current baseline.
- Migration is offered only when a snapshot exists; declining it never loses data (the snapshot stays until the user migrates or a new find-bugs run rewrites it).
