---
name: bounty-setup-project
description: "Bootstrap a local audit project from an Immunefi audit-competition URL. Fetches the contest page, downloads in-scope source from GitHub at the pinned commit/tag (or fetches verified source for on-chain-only contracts), and writes a README.md with the contest description, dates, rewards, scope table, and documentation links. Use this skill when the user supplies an Immunefi audit-competition URL or asks to set up / bootstrap a contest project."
---

# Setup Project

Bootstrap a local audit project directory from an Immunefi audit competition URL.

## Inputs

- An Immunefi audit competition URL, e.g. `https://immunefi.com/audit-competition/<slug>/scope/`
- Optional: target directory name (default: the URL `<slug>`, created in the current working directory)

## Workflow

1. **Fetch the contest page** via `WebFetch` against the provided URL. Extract:
   - project name and short description
   - start date, end date, total reward pool (and sub-pools)
   - **scope items** — for each, capture either:
     - GitHub URL of the form `https://github.com/<owner>/<repo>(/tree|/blob)/<ref>[/path]`, where `<ref>` is a commit hash, tag, or branch, OR
     - blockchain network + deployed address
   - documentation links
   - out-of-scope items (if listed)

   If the page does not include `/scope/`, also fetch the `<base>/scope/` URL — that page lists in-scope assets explicitly.

2. **Choose the target directory.** Default to `<slug>/` (the URL path segment after `audit-competition/`). If the directory already exists and is non-empty, ask the user before overwriting. Create it.

3. **Download each scope item** into `<project_root>/scope/<item-name>/`:
   - **GitHub-hosted:** run

     ```bash
     bash <skill_directory>/scripts/fetch-github-scope.sh <github_url> <project_root>/scope/<item-name>
     ```

     The script clones at the pinned ref and extracts the in-scope path (preserving its original repo-relative structure). It prints `owner`, `repo`, `ref`, `subpath`, and `resolved_commit` on stdout — capture these for the README.
   - **On-chain only (no GitHub):** record chain + address in the README under the scope row, mark local path as `(verified source not fetched)`, and tell the user which addresses still need source. Do not attempt unauthenticated explorer scraping; if the user wants verified source pulled, ask for the relevant explorer API key (e.g. Etherscan) and fetch via its `getsourcecode` endpoint.

   Run multiple GitHub fetches in parallel when there are several scope repos.

4. **Write `<project_root>/README.md`** with these sections (in order):
   - `# <Contest Name>` and a 1–2 sentence description (verbatim or lightly trimmed from the page).
   - `## Source` — the original Immunefi URL.
   - `## Timeline & Rewards` — start, end, total pool, sub-pools.
   - `## Scope` — a table with columns: `Name | Repo | Ref (resolved commit) | Path | Local`. One row per scope item. For on-chain-only items, list `Chain | Address` instead of repo info and use a separate small table or a sub-list.
   - `## Documentation` — bulleted list of links from the page.
   - `## Out of Scope` — bulleted list (omit the section if the page has none).

5. **Report to the user**:
   - the project directory created
   - which scope items were downloaded vs. skipped (and why)
   - any open questions (e.g. on-chain sources awaiting an API key)

## Rules

- **Never commit.** This skill writes files only — do not run `git add`/`git commit` in either the parent repo or any cloned scope. Leave VCS decisions to the user.
- **Pin everything.** If a GitHub URL has no ref (just `/<owner>/<repo>` or trailing slash), the script falls back to the default branch — record the resolved commit hash in the README so the audit target is reproducible.
- **Keep the README factual.** Copy the contest's wording for the description; do not editorialize, summarize rewards loosely, or invent context not on the page.
- **Do not fetch out-of-scope code.** Only download what the page lists as in-scope.
