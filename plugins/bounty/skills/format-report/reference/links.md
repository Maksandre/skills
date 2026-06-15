# Verifying Code Links (shared)

**All code references MUST be markdown links pointing to the existing remote of the current repo.** Do not hardcode remote URLs or guess repo names. Always derive the remote URL from `git remote -v` of the current repository.

Before writing the report:

1. Identify every `file:line` reference in the issue.
2. Determine the remote URL and commit. Run:
   ```bash
   git remote get-url origin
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
   For ranges, use `#L{start}-L{end}`.
5. Use these verified permalinks. Example:
   ```markdown
   In [`src/Vault.sol:153`](https://github.com/org/repo/blob/abc123/src/Vault.sol#L153) the ...
   ```

If a line number doesn't match the repo at the target commit (local file was modified), use the correct line number from that commit and note any discrepancy to the user.

## Rules

- All code links use the remote URL derived from `git remote get-url origin`, never hardcoded or guessed.
- All file paths in text are relative to repo root.
- Every code block must have a language set (e.g. ```solidity, ```bash). No bare ``` blocks.
