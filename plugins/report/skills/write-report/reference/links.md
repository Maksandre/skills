# Verifying Code Links Against the Remote

**Every code reference in the report is a markdown link to the remote of the current repo, and every line number is verified against the REMOTE, not the local working tree.** Do not hardcode or guess repo URLs. Derive the remote from `git remote -v` of the current repository.

**Why remote, not local:** the local working copy can carry inserted review-annotation comments or local edits that shift line numbers. A line read from the working tree (or a local branch that contains those edits) will not match the line a reader sees, and a permalink built from a local line number points at the wrong code. Resolve every line number and permalink against the pristine remote commit.

## Procedure (before writing the report)

1. List every `file:line` reference in the raw report.
2. Fetch the remote and fix the target commit:
   ```bash
   git fetch origin
   git remote get-url origin
   ```
   Convert SSH URLs (`git@github.com:org/repo.git`) to HTTPS (`https://github.com/org/repo`). For the commit, use the in-scope commit the user names; otherwise resolve the tip of the in-scope remote branch (`git rev-parse origin/<branch>`). Never use a local commit or branch that may carry edits.
3. For each reference, confirm the line content matches the claim against the REMOTE commit (this reads the committed blob, not the working tree):
   ```bash
   git show <commit>:<path> | sed -n '<line>p'
   ```
4. Build permalinks from the remote and that commit:
   ```
   https://github.com/<owner>/<repo>/blob/<commit>/<path>#L<line>
   ```
   For ranges, `#L<start>-L<end>`.
5. Use these verified permalinks in the report. Example:
   ```markdown
   In [`src/Vault.sol:153`](https://github.com/org/repo/blob/abc123/src/Vault.sol#L153) the deposit ...
   ```

If a local line number disagrees with the remote at the target commit, the local file drifted. Recompute the correct line from the remote content (`git show <commit>:<path>`), use that, and tell the user about the discrepancy.

If the repo has no remote (or the asset is deployed-only with no public source), tell the user. Anchor references to the local file by relative path without fabricating a permalink, or to a verified on-chain source on the block explorer at the in-scope address and chain.

## Rules

- All code links use the remote URL from `git remote get-url origin`, never hardcoded or guessed.
- All line numbers and permalinks are verified against the remote commit, never the local working tree.
- The report references only code that exists on the public remote at the target commit, never a local-only file, path, or symbol. If the raw report cites something local-only, inline its body into the snippet or rewrite against the public code.
- File paths in prose are relative to repo root.
- Every code block has a language tag. No bare ``` blocks.
