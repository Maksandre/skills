# Sherlock Format

Single markdown file with all sections inline.

## Output Format

Sections in this exact order:

### 1. Title (H1)

```
# {actor} {impact} {affected party}
```

### 2. Summary

Single paragraph describing what happens. Write it as a normal sentence, not a fill-in-the-blanks template. Keep bold to a minimum (root cause and impact are enough).

### 3. Root Cause

For code mistakes:
> In `{file:line}` the {description of what's wrong and why}

For design mistakes:
> The choice to {design choice} is a mistake as {reason}

### 4. Internal Pre-conditions

Numbered list of protocol-internal conditions required for the attack. Format:

> 1. {condition description}

Example:
1. Admin needs to call `setFee()` to set fee to be exactly 1 ETH
2. Number of ETH in the `stake.sol` contract to be at least 500 ETH

### 5. External Pre-conditions

Numbered list of conditions external to the protocol (oracles, gas, external deps). Write `None.` with brief reason if none exist.

Example:
1. ETH oracle needs to go from `4000` to `5000` within 2 minutes
2. Gas price needs to be exactly `100 wei`

### 6. Attack Path

Numbered steps. For example:

1. The work calls `decrease()` and sets `mintFee` to 0.03 ETH.
2. The user calls `mint()` and uses an outdated version as he calls with 0.05 ETH as `msg.value` to pay the 0.03 ETH `mintFee`

### 7. Impact

Single paragraph describing what the affected party loses and what the attacker gains. Write naturally, not as a template.

### 8. PoC

The PoC must be a self-contained reproduction recipe. The judge has ONLY the public contest repo — no access to your local working copy, your `.qa/` directory, or any helper files you wrote during the audit. If they cannot reproduce the bug by following the report verbatim, the finding is invalid.

Required shape:

1. **Clone the contest repo** plus any build step (`forge build` / `stellar contract build` / etc.).
2. **Open or create a specific file** at a path that EXISTS in the public contest commit. If creating new, give the exact new path relative to repo root; if editing, name the existing file.
3. **Inline the FULL test code** in a fenced ```rust / ```solidity / ```typescript block — every import, helper, and assertion the test needs. Do not reference helpers, structs, or constants that only exist in your local working copy. Only use items that exist in the public contest commit.
4. **One-line registration step if required** (e.g. `mod my_poc;` in `lib.rs` for Rust crates; not required for Foundry).
5. **Exact command** the judge runs.
6. **Exact expected output** — copy from a real run, do not invent.

For Sherlock, use a `<details>` wrapper around the inlined test so the body collapses for skim-reading:

````markdown
<details>
<summary>Full reproduction (creates {path} and runs {command})</summary>

```{lang}
{full inlined test code — every import, helper, constant}
```

</details>
````

After the `</details>`, include the exact command and expected output:

````markdown
```bash
$ {command}
{verbatim expected output}
```
````

## PoC must be copy-pasteable (CRITICAL — apply every time, do not need to be reminded)

**Mandatory PoC checklist:**

1. **Inline the full test code.** Every import, helper function, constant, and assertion that the test needs goes inside the report's PoC fenced block. Never write `// ... see local file ...`, never reference functions / structs / constants you wrote yourself unless you also inline them. Do not link to a local PoC file as the PoC — link only to the public contest commit.

2. **Verify every symbol exists in the public commit** before using it. Run `git show <contest-commit>:<path>` (or browse the public GitHub URL) for each helper, struct, or constant you reference. Common pitfalls: `tests/<my-crate>/` may exist only locally; helpers like `register_reserve`, `setup_rewards`, `refresh_oracle_override` may be local. If a symbol does not exist publicly, either inline its body or rewrite the PoC against a public alternative.

3. **Determine the contest commit.** The contest pins a specific commit (usually the "Initial Code Version" or the commit named in the README/scope file). Use `git log --all --oneline -- contracts/` (or the protocol's source root) to find the canonical code commit, and verify all `git show <commit>:<path>` references against THAT commit, not your current `HEAD`. Use the same commit for permalinks.

4. **Reproduction steps must be a numbered list** that begins with `git clone <repo>` and ends with the expected output. The judge should follow it linearly with zero prior context.

5. **Run the PoC at least once before writing the report.** Copy the output verbatim — do not invent or paraphrase.

6. **Avoid name collisions.** If you add a `const` or function at the top level of a public file, pick a name that does not already exist there. When unsure, scope to a `let` binding inside the test function.

7. **Self-check before saving.** Before writing the PoC block, ask yourself "is every identifier in this block defined either in the public contest commit OR inside the block itself?" If not, fix it before saving the report.

### 9. Mitigation

Concrete fix options. Mention migration concerns if any.

## Output File

Save as `{NNN}-{S}.md` in the repo root where:
- `NNN` = next sequence number (check existing files)
- `S` = `H` for high/critical, `M` for medium

## Rules

- Every section must be present
- All code references in Root Cause and Attack Path are markdown permalinks (see `links.md`)
