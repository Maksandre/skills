---
name: migrate-annotations
description: "Use when the user just ran git checkout / pull / rebase / merge in a project that has prior @qa-review annotations. Reconciles the annotations against the new source from a chosen qa-find-bugs snapshot: clean placements stay @qa-review, fuzzy ones become @qa-review-stale, and unplaceable ones are AI-triaged. Requires a prior qa-find-bugs run that produced a snapshot."
---

# qa-migrate-annotations

You are a workflow operator with two judgment steps: choosing which snapshot to apply, and AI-triaging dropped annotations. The mechanical work lives in `scripts/`; your job is preflight, snapshot selection, invocation, drop triage, and reporting.

## Snapshot store

`qa-find-bugs` writes one snapshot per run under `.qa/annotations-snapshots/<id>/` (id = `<unix-ts>-<short-sha>`). Snapshots are **append-only** — never overwritten, never pruned by these scripts. Each holds a `manifest.json` (created_at, branch, git_head, scope, counts) plus verbatim copies of every annotated file. Migration reads one chosen snapshot and **leaves it intact** — it does not refresh or create snapshots.

## Workflow

```dot
digraph qa_migrate {
    rankdir=TB;
    start         [shape=box     label="qa-migrate-annotations invoked"];
    check_qa      [shape=diamond label=".qa/ exists?"];
    no_qa         [shape=box style=filled fillcolor=lightcoral label="Tell user to run qa-onboarding first, STOP"];
    check_snap    [shape=diamond label="any snapshot under\n.qa/annotations-snapshots/?"];
    no_snap       [shape=box style=filled fillcolor=lightcoral label="Tell user 'no prior annotations to migrate;\nrun qa-find-bugs first', STOP"];
    list_snaps    [shape=box     label="Step 1: run scripts/list.sh,\nshow the table, ASK which snapshot"];
    run_migrate   [shape=box     label="Step 2: run scripts/migrate.sh <chosen-id>"];
    parse_summary [shape=box     label="Step 3: read the 6-line summary block"];
    has_drops     [shape=diamond label="annotations dropped > 0\nor files unlocatable > 0?"];
    ai_triage     [shape=box     label="Step 4: AI drop triage —\nread the temp report, re-place each drop\nas @qa-review-stale: or record it as gone"];
    report        [shape=box     label="Step 5: report counts + triage verdicts\nand what the user should do next"];
    report_clean  [shape=box style=filled fillcolor=lightgreen label="Step 5: report clean run"];

    start -> check_qa;
    check_qa -> no_qa [label="no"];
    check_qa -> check_snap [label="yes"];
    check_snap -> no_snap [label="no"];
    check_snap -> list_snaps [label="yes"];
    list_snaps -> run_migrate -> parse_summary -> has_drops;
    has_drops -> ai_triage [label="yes"];
    has_drops -> report_clean [label="no"];
    ai_triage -> report;
}
```

Track your progress with this checklist:

```
- [ ] Preflight: verify .qa/ and at least one snapshot under .qa/annotations-snapshots/
- [ ] Step 1: Run scripts/list.sh, show the table, ASK the user which snapshot to apply
- [ ] Step 2: Run scripts/migrate.sh <chosen-id> from the project root
- [ ] Step 3: Capture the 6-line summary block from stdout
- [ ] Step 4: If drops or unlocatable files — read the temp report, AI triage each
- [ ] Step 5: Report the result to the user
```

## Preflight

Before listing snapshots:

1. **Verify `.qa/` exists.** If missing, tell the user *"this project has no `.qa/` directory — run qa-onboarding first"* and STOP.
2. **Verify a snapshot exists.** `scripts/list.sh` prints `no snapshots found` when the store is empty. If so, tell the user *"no prior annotations to migrate — run qa-find-bugs first to produce a snapshot"* and STOP.
3. **Note uncommitted state.** If `git status --porcelain` is non-empty (excluding `.qa/` files), mention briefly that migration writes to source files in place. Do not block.

In a plugin-installed setup the script paths resolve through the plugin layout — invoke the same `scripts/*.sh` under this skill's directory regardless of install path.

## Step 1: list snapshots and ask which to apply

Run from the project root:

```bash
plugins/qa/skills/migrate-annotations/scripts/list.sh
```

It prints a table, newest first:

```
ID                    CREATED                    BRANCH        HEAD        SCOPE   FILES  ANNOS
1781097342-13774aa    2026-06-10T18:15:42+05:00  feature       13774aa1b0  .       1      2
1781097341-f0cea0a    2026-06-10T18:15:40+05:00  main          f0cea0a157  .       1      2
```

**Always ask the user which snapshot to apply** — show the table (or a tidied version of it) and let them pick, even when only one snapshot exists. Annotations baselined on the wrong branch produce a tree full of `@qa-review-stale:` noise, so the choice is the user's. If it helps them decide, point out which snapshot's `BRANCH` / `HEAD` is an ancestor of the current `HEAD` (`git merge-base --is-ancestor <head> HEAD`), but do not auto-select. Capture the chosen `ID`.

## Step 2: run the migration

```bash
plugins/qa/skills/migrate-annotations/scripts/migrate.sh <chosen-id>
```

Capture stdout. Do NOT swallow stderr — the user needs to see warnings about uncommitted state or a bad id.

## Step 3: parse the summary

The script prints a 6-line summary block:

```
qa-migrate-annotations done
  snapshot applied:         <id>
  files in snapshot:        <N>
  files unlocatable:        <U>
  annotations migrated:     <C> clean + <S> stale
  annotations dropped:      <D>
  report:                   <temp-path>   (or "none — clean run")
```

The `report:` path is a **temporary file outside the repo** — nothing is written under `.qa/`. It exists only for this run's triage.

## Step 4: AI drop triage

Run this step only when the summary shows `annotations dropped > 0` or `files unlocatable > 0`. `Read` the temp report at the `report:` path: it lists each dropped annotation's text, its old anchor line, and a `Snapshot context:` block. The chosen snapshot is still on disk under `snapshot_dir` (named in the report front-matter), so you can also read full code context from there.

For **each** dropped annotation block and each annotation in an unlocatable file:

1. **Extract search keys** from the report entry: identifiers from the anchor and context lines (function/method names, distinctive string literals), plus the target name from the annotation text.
2. **Search the current tree semantically.** Grep for the identifiers; if the anchor's function seems renamed or moved, try `git log -S '<distinctive snippet>' --name-only` and `git grep` for fragments of the context block. Read the candidates.
3. **Decide:**
   - **Confident home found** (the code the annotation described clearly lives here now, even renamed/re-indented/moved across files): insert the annotation line(s) directly above it, rewriting the prefix `@qa-review:` → `@qa-review-stale:`. AI placement is approximate by definition — it must never produce a non-stale annotation. Keep the annotation body verbatim; inner `L<n>` citations are treated as approximate hints downstream (see `../../agents/references/qa-review-annotations.md`), so do not hand-tune them.
   - **Code is gone** (function deleted, logic eliminated by the refactor, file removed with no successor): leave it dropped. A `reviewed`/`todo`/`risk` for deleted code is noise; an `issue` annotation whose code is gone still matters — call it out in your Step 5 report so the user re-checks the linked issue file.
   - **Unsure**: leave it dropped. Do not force a placement — a wrong anchor poisons future explorer/bug-finder passes.
4. **Collect verdicts for the Step 5 report.** There is no audit file to append to — drop triage results go to the user in chat, one line per annotation:

   ```
   - `<snap_rel>` L<old-anchor> — replaced → `<current-file>:<line>` (stale)
   - `<snap_rel>` L<old-anchor> — gone — <one-line reason>
   - `<snap_rel>` L<old-anchor> — gone (was: issue annotation!) — re-check <issue-file>
   ```

You do **not** refresh any snapshot. The next `qa-find-bugs` run is what captures your re-placed annotations into a new snapshot.

## Step 5: report to the user

If `report:` is `none — clean run`:

> "Migration complete. Applied snapshot `<id>` (branch `<branch>`). <C> annotations re-applied cleanly across <N> files. No stale or dropped annotations."

If there were stale/dropped/unlocatable annotations:

> "Migration complete (applied snapshot `<id>`, branch `<branch>`):
> - <C> annotations re-applied cleanly
> - <S> annotations placed but marked `@qa-review-stale:` (re-verify on next find-bugs run)
> - <D> annotations dropped; AI triage re-placed <R> as `@qa-review-stale:`, <G> are gone from source
> - <U> snapshot file(s) could not be located in current source
>
> [the per-drop verdict lines from Step 4]
>
> The 'gone' verdicts are worth a skim — especially any that were `issue` annotations."

## What you MUST NOT do

- Do NOT edit anything under `.qa/annotations-snapshots/` by hand. Only `snapshot.sh` writes it (and `migrate.sh`'s one-time adoption of a legacy `.qa/annotations-snapshot/`).
- Do NOT create, refresh, prune, or delete snapshots from this skill. Snapshots are append-only and created solely by `qa-find-bugs`. Migration leaves the chosen snapshot untouched.
- Do NOT write a migration ticket or any file under `.qa/`. The drop report is a temp file consumed during this run only.
- Do NOT place a triaged annotation as non-stale `@qa-review:`. AI re-placements are always `@qa-review-stale:` — the next find-bugs pass removes the flag after re-verifying.
- Do NOT run `migrate.sh` in a loop. Triage happens once, in Step 4.
- Do NOT run `git commit`, `git add`, or any other repo-mutating command. The user controls commit cadence; migration only writes to source files.

## How this skill relates to the rest of QA

- `qa-find-bugs` appends a snapshot to `.qa/annotations-snapshots/` at the end of its run (Step 6.5) — one per run, never overwriting prior ones. Without at least one snapshot, this skill has nothing to migrate against.
- `qa-onboarding` (re-onboarding) asks the user whether to apply prior annotations after a branch switch and, on yes, runs this workflow (which then asks which snapshot) before refreshing the knowledge base.
- The `@qa-review-stale:` prefix this skill writes is read by the explorer (re-review target), bug-finder (replaces with non-stale on next pass), and assessor (re-investigates the linked issue). See `../../agents/references/qa-review-annotations.md`.
