---
name: bounty-format-report
description: Use when the user wants to format a bug report or vulnerability finding into an audit-contest submission (Sherlock or Code4rena). Triggers on "format report", "format finding", "sherlock report", "code4rena submission", or when asked to turn a finding into a contest submission.
---

# Format Issue for Audit Contest

Takes a single issue (file path or inline description provided by the user) and produces a contest-formatted markdown report. Supports two formats: **Sherlock** and **Code4rena**.

## How to Use

1. **Ask the user which format** to use: `sherlock` or `code4rena`. Do not assume — the two formats have different structures and field requirements. If the user already specified the format in their request, skip the question.
2. Read the issue (file path or inline text the user provided).
3. Verify all code references against the local repo using `reference/links.md`.
4. Read the chosen format's instructions:
   - Sherlock → `reference/sherlock.md`
   - Code4rena → `reference/code4rena.md`
5. Produce the output file following that reference exactly.

## Shared Rules (apply to both formats)

- All code links are verified permalinks derived from `git remote get-url origin` (see `reference/links.md`). Never hardcode or guess repo URLs.
- Every code block has an explicit language tag. No bare ``` blocks.
- All file paths in text are relative to repo root.
- No emojis. No em-dashes. No arrows or other special unicode — stick to characters on a standard keyboard.
- Bold sparingly, only for genuinely important terms. Do not bold-prefix every list item.
- Write like a human security researcher, not a template slot-filler.
- Output file is saved as `{NNN}-{S}.md` in the repo root: `NNN` = next sequence number, `S` = `H` (high/critical) or `M` (medium).

## PoC must be copy-pasteable (CRITICAL — applies to both formats)

The judge has ONLY the public contest repo. They do not have your local working copy, your `.qa/` directory, your custom test crates, or any helper files you wrote during the audit. If they cannot reproduce the bug by following the report verbatim, the finding is invalid.

Apply this checklist every time without being reminded:

1. **Determine the contest commit before anything else.** Run `git log --all --oneline -- contracts/` (or the protocol source root) to find the canonical "Initial Code Version" / scope commit. Use that commit for all permalinks AND for verifying every symbol the PoC references. Do not use your current `HEAD` — it likely contains your own changes.

2. **Verify every symbol you cite exists in the public commit.** For each helper, struct, constant, or test crate you mention: run `git show <contest-commit>:<path>` (or browse the public GitHub URL). Common traps:
   - `tests/<your-crate>/` may exist only locally.
   - Helpers (`register_reserve`, `setup_rewards`, `refresh_oracle_override`, etc.) may be functions you wrote, not public utilities.
   - Constants (`TOKEN_UNIT`, custom test helpers) likewise.
   If a symbol does not exist publicly, either inline its body in the PoC block or rewrite the PoC against a public alternative.

3. **Inline the full test code.** Every import, helper function, constant, and assertion needed for the test goes inside the PoC fenced block. Never write `// ... see local file ...` and never reference local functions without inlining them.

4. **Reproduction steps must be a numbered list** beginning with `git clone <repo>` and ending with the expected output. Include:
   - clone + build (any framework-specific compile step like `forge build` / `stellar contract build`)
   - exact path to open or create
   - the FULL inlined test code as a fenced block with explicit language tag
   - any registration step (e.g. `mod <name>;` in `lib.rs` for Rust crates)
   - the exact command to run
   - the verbatim expected output

5. **Run the PoC at least once before writing the report.** Copy the output verbatim — pass/fail line, printed numbers, all of it. Do not invent or paraphrase.

6. **Avoid name collisions.** If you add a top-level `const` or `fn` to a public file, pick a name that does not already exist in that file. When unsure, scope to a `let` binding inside the test function.

7. **Self-check before saving.** Ask: "is every identifier in this PoC block defined either in the public contest commit OR inside the block itself?" If not, fix it before writing the report.

## Format-specific details

See `reference/sherlock.md` and `reference/code4rena.md` for the exact section structure, field layout, and rules of each format. Both formats incorporate the copy-pasteability checklist above.
