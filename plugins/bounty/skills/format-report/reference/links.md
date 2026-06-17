# Verifying Code Links (shared)

**All code references MUST be markdown links pointing to the existing remote of the current repo, and every line number MUST be verified against the REMOTE, not the local working tree.** Do not hardcode remote URLs or guess repo names. Always derive the remote URL from `git remote -v` of the current repository.

**Why remote, not local:** the local working copy may carry inserted review-annotation comments that shift line numbers. A line read from the working tree (or from a local branch that contains those annotations) will not match the line a judge or reviewer sees, and a permalink built from a local line number points at the wrong code. Resolve every line number and permalink against the pristine remote commit.

Before writing the report:

1. Identify every `file:line` reference in the issue.
2. Fetch the remote and determine the target commit. Run:
   ```bash
   git fetch origin
   git remote get-url origin
   ```
   Convert SSH URLs (e.g. `git@github.com:org/repo.git`) to HTTPS (`https://github.com/org/repo`). For the commit, use the contest / in-scope commit the program or user specifies; otherwise resolve the tip of the in-scope remote branch (`git rev-parse origin/<branch>`). Never use a local commit or branch that may carry annotations.
3. For each reference, verify the line content matches the claim against the REMOTE commit (this reads the committed blob, not the working tree):
   ```bash
   git show {remote_commit}:{path} | sed -n '{line}p'
   ```
4. Build permalink URLs using the remote and the remote commit from steps 2-3:
   ```
   https://github.com/{owner}/{repo}/blob/{remote_commit}/{path}#L{line}
   ```
   For ranges, use `#L{start}-L{end}`.
5. Use these verified permalinks. Example:
   ```markdown
   In [`src/Vault.sol:153`](https://github.com/org/repo/blob/abc123/src/Vault.sol#L153) the ...
   ```

If a line number doesn't match the remote at the target commit, the local file drifted (inserted annotations or local edits) — recompute the correct line number from the remote content (`git show {remote_commit}:{path}`), use that, and note the discrepancy to the user.

For an asset that is deployed-only with no public source repo, anchor references to the verified on-chain source on the block explorer at the in-scope address and chain.

## Rules

- All code links use the remote URL derived from `git remote get-url origin`, never hardcoded or guessed.
- All line numbers and permalinks are verified against the remote commit, never the local working tree.
- The report references only code that exists on the public remote at the target commit — never a local-only file, path, or symbol.
- All file paths in text are relative to repo root.
- Every code block must have a language set (e.g. ```solidity, ```bash). No bare ``` blocks.
