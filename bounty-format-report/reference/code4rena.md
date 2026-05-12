# Code4rena Format

Code4rena's submission form has **five separate fields**. Produce one markdown file that mirrors them so it can be copy-pasted field by field.

The fields:
1. **Severity rating** (dropdown — High / Medium / QA)
2. **Title** (plain text, max 255 chars)
3. **Links to root cause** (one or more GitHub permalinks with line numbers)
4. **Vulnerability details** (markdown)
5. **Proof of Concept (PoC)** (markdown — coded, runnable PoC required for H/M)

## Output File Structure

Produce a single markdown file with clearly delimited sections, one per form field, so the user can copy each block into the form.

```markdown
## Severity

{High | Medium}

## Title

{one-line summary, <= 255 chars, plain text, no markdown}

## Links to root cause

- {permalink with #L line range}
- {permalink with #L line range}

## Vulnerability details

### Summary
{1-3 sentence plain-language description of the bug}

### Vulnerability Details
{Detailed explanation: where the bug lives, why the code is wrong, and the conditions under which it triggers. Reference code with markdown permalinks. Use markdown math notation if needed for calculations.}

### Impact
{What the protocol/users lose and what the attacker gains. Be concrete: funds drained, DoS scope, value at risk. Tie the impact to Code4rena severity criteria.}

### Recommended Mitigation Steps
{Concrete fix. Patch snippet or precise change description.}

## Proof of Concept

{Self-contained reproduction recipe. See "PoC must be copy-pasteable" below — this is the most important rule of the skill, get it wrong and the report is useless. Required shape:

1. **Clone the contest repo** (`git clone <url> && cd <repo>` plus any build step like `forge build` / `stellar contract build`).
2. **Open or create a specific file** at a path that EXISTS in the public contest commit. If creating new, give the exact new path; if editing, name the existing file.
3. **Inline the FULL test code** in a fenced ```rust / ```solidity / ```typescript block — every import, helper, and assertion the test needs. Do not reference helpers, structs, or constants that only exist in the local working copy. Only use items that exist in the public contest commit (`Setup`, `TestProtocol`, public WASM imports, public setup helpers, etc.).
4. **One-line registration step if required** by the test framework (e.g. `mod my_poc;` in `lib.rs` for Rust; nothing for Foundry).
5. **Exact command** the judge runs.
6. **Exact expected output** (test name, pass/fail line, any printed assertions). Copy it from a real run; do not invent it.}
```

## Rules and Best Practices

- **Title**: free-form, plain text, no markdown, no leading severity prefix (severity is its own field). Max 255 chars. Make it specific — it is what the judge sees first.
- **Links to root cause**: permalinks ONLY (see `links.md`). One link per line. Use line ranges (`#L44-L55`) when the root cause spans multiple lines.
- **Vulnerability details**: GitHub-flavored markdown, math supported. Keep it concise — judges read many reports. No fluff, no boilerplate.
- **Severity**: pick High or Medium per Code4rena's severity framework. QA (Low/Governance) goes into a single consolidated QA report — out of scope for this skill, which formats one finding at a time.
- No emojis. No em-dashes. No special unicode.
- Do not paste full source files into Vulnerability details — use permalinks. PoC is the only place to inline code, and only the test/exploit code, not protocol source.
- Every code block has an explicit language tag.
- Write like a human auditor: prose, not template slot-fill.

## PoC must be copy-pasteable (CRITICAL)

The judge has ONLY the public contest repo. They do not have your local working copy, your `.qa/` directory, your custom test crates, or any helper files you wrote during the audit. If they cannot reproduce the bug by following the report verbatim, the finding is invalid.

**Mandatory PoC checklist** — apply every time, do not ask the user to remind you:

1. **Inline the full test code.** Every import, helper function, constant, and assertion that the test needs goes inside the report's PoC fenced block. Never write `// ... see local file ...`, never reference functions / structs / constants you wrote yourself unless you also inline them. Do not link to a local PoC file as the PoC — link only to the public contest commit.

2. **Verify every symbol exists in the public commit** before using it. Run `git show <contest-commit>:<path>` (or browse the public GitHub URL) for each helper, struct, or constant you reference. Common pitfalls: `tests/<my-crate>/` may exist only locally; helpers like `register_reserve`, `setup_rewards`, `wire_incentives_to_router`, `refresh_oracle_override` may be local. If a symbol does not exist publicly, either inline its body or rewrite the PoC against a public alternative.

3. **Determine the contest commit.** The contest pins a specific commit (usually the "Initial Code Version" or the commit named in the README/scope file). Use `git log --all --oneline -- contracts/` (or the protocol's source root) to find the canonical code commit, and verify all `git show <commit>:<path>` references against THAT commit, not your current `HEAD`. Use the same commit for permalinks.

4. **Reproduction steps must be a numbered list** that begins with `git clone <repo>` and ends with the expected output. The judge should be able to follow it linearly with zero prior context. Steps to include:
   - clone + build (any framework-specific compile step)
   - which existing file to open (or new file to create) with the exact path relative to repo root
   - the FULL inlined test code as a fenced code block
   - any registration step (e.g. `mod <name>;` in `lib.rs` for Rust crates; not needed for Foundry)
   - the exact `cargo test ...` / `forge test ...` command
   - the exact expected output

5. **Run the PoC at least once before writing the report.** Copy the output verbatim — do not invent or paraphrase. Pass/fail line, printed numbers, all of it.

6. **Avoid name collisions.** If you add a `const` or function at the top level of a public file, pick a name that does not already exist there. When unsure, scope to a `let` binding inside the test function.

7. **Skill-internal reminder when generating a PoC section:** Before writing the PoC fenced block, ask yourself "is every identifier in this block defined either in the public contest commit OR inside the block itself?" If not, fix it before saving the report.

## Output File Name

Save as `{NNN}-{S}.md` in the repo root where:
- `NNN` = next sequence number (check existing files)
- `S` = `H` for high, `M` for medium
