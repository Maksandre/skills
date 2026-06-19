---
name: format-report
description: Use when the user wants to format a bug report or vulnerability finding into a contest or bug-bounty submission (Sherlock, Code4rena, or Immunefi). Triggers on "format report", "format finding", "sherlock report", "code4rena submission", "immunefi report", or when asked to turn a finding into a contest or bounty submission.
---

# Format Issue for Submission

Takes a single issue (file path or inline description provided by the user) and produces a formatted markdown report. Supports three formats: **Sherlock**, **Code4rena**, and **Immunefi**.

## How to Use

1. **Ask the user which format** to use: `sherlock`, `code4rena`, or `immunefi`. Do not assume — each format has a different structure and field requirements. If the user already specified the format in their request, skip the question.
2. Read the issue (file path or inline text the user provided).
3. Verify all code references against the REMOTE using `reference/links.md` (never trust local line numbers — see the remote-verification rule below).
4. Read the chosen format's instructions:
   - Sherlock → `reference/sherlock.md`
   - Code4rena → `reference/code4rena.md`
   - Immunefi → `reference/immunefi.md`
5. Produce the output file following that reference exactly.

## Shared Rules (apply to all formats)

- **Verify every line number and code link against the REMOTE, never the local working tree.** The local copy may carry inserted review-annotation comments that shift line numbers, so a line read locally will not match what a judge or reviewer sees, and a permalink built from a local line points at the wrong code. Always `git fetch` and resolve line numbers and permalinks against the pristine remote commit (the contest / in-scope commit, or `origin/<branch>`), per `reference/links.md`. If a local line number disagrees with the remote at that commit, the local file drifted — recompute from the remote.
- **Reference only what exists on the public remote.** The report must contain nothing local-only: no internal working-directory names, no local-only scratch files, notes, or directories, and no helper that exists only on your machine. The judge or reviewer has only the public repo or the in-scope asset. Every path, symbol, and link in the report is verified to exist on the remote at the target commit. If a symbol exists only locally, inline its body or rewrite against a public alternative.
- **Never leak internal audit vocabulary into the report (HARD BAN).** The reviewer does not know — and must not see — the audit tooling's internal terms. The following MUST NOT appear anywhere in the output report: `L1`, `L2`, "L1/L2", "test layer" / "layer mapping", `.qa`, `.qa/` paths, "target", "target group", `@qa-review` / "annotation" (as a label on the bug), "explorer" / "bug-finder" / "poc-writer" / "skeptic" / "advocate" / "assessor", internal issue statuses ("suspected" / "reproduced" / "confirmed" / "known" / "challenged" / "out-of-scope"), issue-file names, ticket IDs, and any other find-bugs / qa-skill jargon. Translate everything into plain reviewer-facing language: describe a test as "a proof of concept" or "a test", not "an L2 test"; describe the bug by its behavior, not by an internal status or target name. Before saving, scan the report for these terms and remove every one.
- All code links are verified permalinks derived from `git remote get-url origin` (see `reference/links.md`). Never hardcode or guess repo URLs.
- Every code block has an explicit language tag. No bare ``` blocks.
- All file paths in text are relative to repo root.
- No emojis. No em-dashes. No arrows or other special unicode — stick to characters on a standard keyboard.
- Bold sparingly, only for genuinely important terms. Do not bold-prefix every list item.
- Output file is saved as `{NNN}-{S}.md` in the repo root: `NNN` = next sequence number, `S` = `H` (high/critical) or `M` (medium). Immunefi has no contest filename convention — use this same scheme so local reports stay ordered.

## No AI slop (apply to every report, every line of prose)

Write like a security researcher, not a language model. Before saving, strip the AI tells:

- Cut filler and throat-clearing openers ("It is important to note", "In order to", "Here's what happens"). State the fact.
- No "not X, but Y" contrasts, no rhetorical setups, no negative-listing for drama. Say Y directly.
- Active voice with a real subject. No inanimate actors ("the vulnerability allows", "the flaw enables") — name who does what.
- Be specific. No vague declaratives ("the implications are significant") — name the exact funds, amount, or code path.
- Vary sentence length and rhythm. Two items beat three. No metronomic lists.
- Kill adverbs and hedging. No em-dashes, no pull-quote one-liners, no emojis. Trust the reader.

## PoC must be copy-pasteable (CRITICAL — applies to all formats)

The judge or reviewer has ONLY the public contest repo or in-scope asset. They do not have your local working copy, your custom test crates, or any local-only helper files you wrote during the audit. If they cannot reproduce the bug by following the report verbatim, the finding is invalid.

Apply this checklist every time without being reminded:

1. **Determine the target commit before anything else, and fetch it from the remote.** Run `git fetch origin`, then find the canonical "Initial Code Version" / in-scope commit (`git log --all --oneline -- contracts/` or the protocol source root, cross-checked against the remote). Use that remote commit for all permalinks, for resolving every line number, AND for verifying every symbol the PoC references. Do not use your current `HEAD` or a local branch — it likely contains your own changes or inserted review annotations that shift line numbers.

2. **Verify every symbol and line you cite exists in the public remote commit.** For each helper, struct, constant, or test crate you mention: run `git show <remote-commit>:<path>` (or browse the public GitHub URL) — never read the line from the working tree. Common traps:
   - A local test crate or directory may exist only on your machine.
   - Helpers (`register_reserve`, `setup_rewards`, `refresh_oracle_override`, etc.) may be functions you wrote, not public utilities.
   - Constants (`TOKEN_UNIT`, custom test helpers) likewise.
   - Line numbers read locally may be off because the working copy carries inserted annotation comments — always recompute from the remote.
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

   **One PoC, the most significant one.** If the audit produced several PoC tests for this finding (a minimal proof the bug exists, a fuller proof of its impact, or several variants), inline only the single most significant one — the test that most directly demonstrates the highest-impact, in-scope consequence. Do not dump every test into the report; pick the one that proves the worst realistic outcome and inline that. You may note in one line that other variants exist.

6. **Avoid name collisions.** If you add a top-level `const` or `fn` to a public file, pick a name that does not already exist in that file. When unsure, scope to a `let` binding inside the test function.

7. **Self-check before saving.** Ask: "is every identifier in this PoC block defined either in the public contest commit OR inside the block itself?" If not, fix it before writing the report.

## Format-specific details

See `reference/sherlock.md`, `reference/code4rena.md`, and `reference/immunefi.md` for the exact section structure, field layout, and rules of each format. All three incorporate the copy-pasteability and remote-verification rules above. Immunefi additionally covers severity classification, the mainnet-fork PoC requirement (`immunefi-team/forge-poc-templates`), and Responsible Publication categories.
