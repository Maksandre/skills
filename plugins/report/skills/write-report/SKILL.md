---
name: write-report
description: Use when the user wants to turn a raw bug report or vulnerability finding into a polished security-finding report. Triggers on "write the report", "format this finding", "turn this bug into a report", "clean up this finding", or when handed a finding file and asked to produce a report.
---

# Write Security Finding Report

Takes a raw bug report (a file path the user provides) and rewrites it into a clean, concise finding in a single house style blended from Pashov Audit Group and Trail of Bits. Works for any software, not one language or domain: match the style to whatever codebase the finding is about.

## How to Use

1. **Read the input.** The user gives a file path to the raw report. Read it. It may hold one finding or several.
2. **Understand the finding before rewriting it.** Decide whether you actually understand the bug: the flawed code, why it is wrong, the path that triggers it, and who loses what. If any of that is unclear, ambiguous, or missing from the raw report, investigate the code before writing (see "Investigate when unsure" below). Do not paraphrase a finding you cannot explain.
3. **Resolve the output destination.** If the user passed an output path, write there. If not, ask which they want:
   - **Separate file** (you pick a sensible name next to the input, e.g. `<input>-report.md`, or whatever the user names), or
   - **Overwrite the input file** in place.
   Do not assume. Ask before overwriting anything.
4. **Verify every code reference against the remote** before writing a single line. Local files may be altered (inserted review notes, local edits) and line numbers drift. See `reference/links.md`. Never name a file, symbol, or line that you have not confirmed exists on the remote at the target commit.
5. **Rewrite each finding** into the house template in `reference/style.md`.
6. **Strip the AI slop** from every line of prose (see below) before saving.
7. Write the output file.

## Investigate when unsure

A clean report of a misunderstood bug is worse than a messy one: it reads as authoritative while being wrong. If you are not sure what the raw report means, find out before you write.

- **Read the cited code.** Open the files, functions, and lines the report points at (on the remote at the target commit, per `reference/links.md`). Trace the call path that triggers the bug and confirm the mechanism the report claims. If the report cites nothing, locate the relevant code yourself from its description.
- **Confirm the impact is real.** Check that the consequence the report asserts actually follows from the code: the funds can move, the revert can fire, the access check can be bypassed. If the code contradicts the report, trust the code.
- **Never fabricate to fill a gap.** Do not invent a mechanism, an attack path, a number, or an impact to make the finding read well. An unsupported claim in a security report is a false positive.
- **Ask the user when the code cannot resolve it.** If the report's intent stays ambiguous after you read the code (which of two behaviors it means, an off-chain assumption you cannot verify, a missing repo or commit), ask the user a specific question instead of guessing. State what you found and what you still need.
- **Downgrade or flag what you cannot confirm.** If investigation shows the impact is weaker than claimed, or you cannot reproduce the path, say so plainly in the report and to the user rather than writing the original claim as fact.

## Core rules

- **Verify line numbers against the remote at an exact commit, never the local working tree.** The local copy can carry inserted annotation comments or local edits that shift lines, so a line read locally will not match what a reader sees and a permalink built from a local line points at the wrong code. `git fetch` and resolve every line number and permalink against the pristine remote commit (the in-scope commit the user names, or `origin/<branch>`). Full procedure in `reference/links.md`. If a local line disagrees with the remote, the local file drifted: recompute from the remote and tell the user.
- **Reference only what exists on the public remote.** No local-only file names, scratch notes, helper paths, or symbols that live only on your machine. Every path, symbol, and link in the report is one a reader can open in the public repo at the target commit. If the raw report cites something local-only, either inline its body into the snippet or rewrite the reference against the public code. If no remote exists, say so to the user and anchor references to the local file by relative path without fabricating a permalink.
- **Keep code examples concise.** Embed the few lines that prove the bug, not the whole function. Strip comments that do not carry weight; keep a comment only when it is part of the evidence. Mark the offending line with a leading `@>` arrow so the reader's eye lands on it. Every fenced block gets an explicit language tag matching the target language. No bare ``` blocks.
- **One scenario, the worst realistic one.** If the raw report has several walkthroughs or PoCs, keep the single one that proves the highest-impact, in-scope consequence. Note in one line that variants exist if it matters.
- **Stay clear and concise.** Short titles that name the bug and its consequence. Lead each finding with one sentence stating the flaw, then the mechanism, then the impact. Cut everything that does not help a reader understand or fix the bug.
- **Plain keyboard characters only.** No emojis, no em-dashes, no arrows or special unicode in prose (the `@>` in-code marker is the one allowed exception). Bold sparingly, only for genuinely load-bearing terms.

## No AI slop (every report, every line of prose)

Write like a security researcher, not a language model. Apply the [stop-slop](../../../../.claude/skills/stop-slop/SKILL.md) rules. Before saving, strip the tells:

- Cut filler and throat-clearing openers ("It is important to note", "In order to", "Here's what happens"). State the fact.
- No "not X, but Y" contrasts, no rhetorical setups, no negative-listing for drama. Say Y directly.
- Active voice with a real subject. Name who does what instead of "the vulnerability allows" or "the flaw enables".
- Be specific. No vague declaratives ("the implications are significant"). Name the exact funds, amount, value, or code path.
- Vary sentence length and rhythm. Two items beat three. No metronomic lists.
- Kill adverbs and hedging. No em-dashes, no pull-quote one-liners, no emojis. Trust the reader.

## Output structure

See `reference/style.md` for the exact finding template, the metadata block, severity classification, the scenario walkthrough, and worked examples. Follow it.
