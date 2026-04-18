---
name: qa-format-sherlock
description: Use when the user wants to format a bug report or vulnerability finding into a Sherlock audit contest issue. Triggers on "format for sherlock", "sherlock report", "sherlock issue", or when asked to create an audit submission from a finding.
---

# Format Issue for Sherlock Audit Contest

Takes a single issue (file path or inline description provided by the user) and produces a Sherlock-formatted markdown report.

## How to Use

User provides the issue to format, either a file path or inline text. Read it, then produce the output.

## Output Format

A single markdown file with these sections in this exact order:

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

Example: - Admin needs to call setFee() to set fee to be exactly 1 ETH - Number of ETH in the stake.sol contract to be at least 500 ETH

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

**Do NOT copy-paste source code from files. Use placeholder references instead.**

For each POC file, emit:

````markdown
<details>
<summary>{what this POC proves} ({path/to/file})</summary>

```{lang}
{{path/to/file}}
```

</details>
````

If expected output exists, add it after the `</details>`:

````markdown
```bash
$ ./run-command
expected output
```
````

If shared dependencies exist (test utils, build config), list them first with the same placeholder pattern.

### 9. Mitigation

Concrete fix options. Mention migration concerns if any.

## Output File

Save as `{NNN}-{S}.md` in the repo root where:
- `NNN` = next sequence number (check existing files)
- `S` = `H` for high/critical, `M` for medium

## Verifying Code Links

**All code references in Root Cause and Attack Path MUST be markdown links pointing to the existing remote of the current repo.** Do not hardcode remote URLs or guess repo names. Always derive the remote URL from `git remote -v` of the current repository.

Before writing the report:

1. Identify every `file:line` reference in the issue.
2. Determine the remote URL and commit. Run:
   ```bash
   git remote get-url origin   # get the actual remote URL
   ```
   Convert SSH URLs (e.g. `git@github.com:org/repo.git`) to HTTPS (`https://github.com/org/repo`). Use the user-specified commit, or fall back to the initial commit of the repo.
3. For each reference, verify the line content matches the claim against the local repo at that commit:
   ```bash
   git show {commit}:{path} | sed -n '{line}p'
   ```
4. Build permalink URLs using the remote derived in step 2:
   ```
   https://github.com/{owner}/{repo}/blob/{commit_sha}/{path}#L{line}
   ```
5. Use these verified permalinks in the Root Cause and Attack Path sections. Example:
   ```markdown
   In [`mpt-crypto/src/commitments.c:153`](https://github.com/org/repo/blob/abc123/mpt-crypto/src/commitments.c#L153) the ...
   ```

If a line number doesn't match the repo at the target commit (local file was modified), use the correct line number from that commit and note any discrepancy to the user.

## Rules

- All code links use the remote URL derived from `git remote get-url origin`, never hardcoded or guessed
- Every code block must have a language set (e.g. ```c, ```cpp, ```bash, ```cmake). No bare ``` blocks
- Never inline full source code, always use `{{path}}` placeholders
- All file paths in text are relative to repo root
- No emojis
- Every section must be present
- Write like a human
- No em-dashes, use commas or semicolons. No arrows or other special unicode. Stick to characters you can type on a standard keyboard
- Do not bold-prefix every list item or step. Bold sparingly, only for genuinely important terms
- Avoid robotic template-fill patterns. Each section should read as natural prose written by a security researcher, not as a slot-filling exercise
