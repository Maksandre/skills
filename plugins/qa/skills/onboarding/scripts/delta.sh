#!/usr/bin/env bash
# delta.sh — detect what changed since the last onboarding run and generate
# tech-writer delta tickets for re-onboarding.
#
# Usage (from the project root):
#   scripts/delta.sh             # compute delta, write .qa/tickets/delta-*.md, print summary
#   scripts/delta.sh --record    # set config.json last_onboarded_head = current HEAD, exit
#   scripts/delta.sh --help
#
# Reads:    .qa/config.json (last_onboarded_head baseline)
# Writes:   .qa/tickets/delta-<category>.md (one per affected knowledge category);
#           with --record: updates .qa/config.json
#
# Exit codes:
#   0 — delta computed (possibly empty) or baseline recorded
#   1 — preflight failed (no .qa/, no git repo)
#   2 — script invoked incorrectly

set -u

CONFIG=".qa/config.json"
TICKETS_DIR=".qa/tickets"
MAX_FILES_PER_TICKET=200
MAX_COMMITS_IN_LOG=50

mode="delta"
case "${1:-}" in
  "")          ;;
  --record)    mode="record" ;;
  --help|-h)   sed -n '2,12p' "$0"; exit 0 ;;
  *)           echo "error: unknown flag $1" >&2; exit 2 ;;
esac

# --- Preflight ---
if [ ! -f "$CONFIG" ]; then
  echo "error: $CONFIG not found — run qa-onboarding init first" >&2
  exit 1
fi
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "error: not a git repository — delta detection needs git history" >&2
  exit 1
fi

HEAD_SHA="$(git rev-parse HEAD 2>/dev/null || echo "")"
if [ -z "$HEAD_SHA" ]; then
  echo "error: repository has no commits" >&2
  exit 1
fi

config_baseline() {
  awk -F'"' '/"last_onboarded_head"[[:space:]]*:/ {
    for (i = 1; i <= NF; i++) if ($i ~ /^[0-9a-f]{7,40}$/) { print $i; exit }
  }' "$CONFIG"
}

# --- --record: persist current HEAD as the new baseline ---
if [ "$mode" = "record" ]; then
  tmp_cfg="$(mktemp)"
  if grep -q '"last_onboarded_head"' "$CONFIG"; then
    # Replace the existing value (string or null)
    sed -E 's|("last_onboarded_head"[[:space:]]*:[[:space:]]*)("[0-9a-f]+"\|null)|\1"'"$HEAD_SHA"'"|' "$CONFIG" > "$tmp_cfg"
  else
    # Insert before the closing brace (legacy config without the key)
    awk -v sha="$HEAD_SHA" '
      /^\}/ && !done { printf ",\n  \"last_onboarded_head\": \"%s\"\n", sha; done = 1 }
      { print }
    ' "$CONFIG" | awk 'NR > 1 { print prev } { prev = $0 } END { print prev }' > "$tmp_cfg"
    # The insert above is fragile for arbitrary JSON; fall back to a full rewrite
    # if the result is not parseable-looking.
    if ! grep -q '"last_onboarded_head"' "$tmp_cfg"; then
      branch="$(awk -F'"' '/"branch"/ { print $4; exit }' "$CONFIG")"
      printf '{\n  "branch": "%s",\n  "last_onboarded_head": "%s"\n}\n' "${branch:-main}" "$HEAD_SHA" > "$tmp_cfg"
    fi
  fi
  mv "$tmp_cfg" "$CONFIG"
  echo "recorded last_onboarded_head: $HEAD_SHA"
  exit 0
fi

# --- Delta computation ---
BASELINE="$(config_baseline)"

print_summary() {
  # Args: baseline_label commits files renames toolchain tickets
  echo "qa-onboarding delta"
  echo "  baseline:         $1"
  echo "  head:             $HEAD_SHA"
  echo "  commits:          $2"
  echo "  files changed:    $3"
  echo "  pure renames:     $4 (excluded — migrate-annotations covers them)"
  echo "  toolchain:        $5"
  echo "  tickets:          $6"
}

if [ -z "$BASELINE" ]; then
  print_summary "none — no delta possible; record baseline with --record" 0 0 0 "unknown" "none"
  exit 0
fi
if ! git cat-file -e "$BASELINE" 2>/dev/null; then
  print_summary "$BASELINE (not in this repository — history rewritten?)" 0 0 0 "unknown" "none"
  exit 0
fi
if [ "$BASELINE" = "$HEAD_SHA" ]; then
  print_summary "$BASELINE" 0 0 0 "unchanged" "none"
  exit 0
fi

# Classify changed files. git diff --name-status baseline..HEAD:
#   M\tpath | A\tpath | D\tpath | R<score>\told\tnew
# Pure renames (R100) are excluded — annotation migration already handled them
# and they carry no new knowledge. Partial renames (R<100) count as changes to
# the NEW path.
DIFF_RAW="$(git diff --name-status "$BASELINE..$HEAD_SHA" 2>/dev/null)"

classify="$(printf '%s\n' "$DIFF_RAW" | awk -F'\t' '
  function category(p) {
    # toolchain / dependencies surface
    if (p ~ /(^|\/)(package\.json|package-lock\.json|yarn\.lock|pnpm-lock\.yaml|bun\.lockb?|Cargo\.(toml|lock)|go\.(mod|sum)|requirements[^\/]*\.txt|pyproject\.toml|poetry\.lock|Pipfile(\.lock)?|pom\.xml|build\.gradle[^\/]*|settings\.gradle[^\/]*|gradle\.properties|Makefile|makefile|CMakeLists\.txt|Dockerfile[^\/]*|docker-compose[^\/]*|Jenkinsfile|\.gitlab-ci\.yml)$/) return "dependencies"
    if (p ~ /^\.github\/workflows\//) return "dependencies"
    # tests
    if (p ~ /(^|\/)(tests?|__tests__|spec)\//) return "testing"
    if (p ~ /(\.(test|spec)\.[A-Za-z0-9]+|_test\.[A-Za-z0-9]+)$/) return "testing"
    if (p ~ /(^|\/)(test_[^\/]+\.py|conftest\.py)$/) return "testing"
    # docs / product surface
    if (p ~ /(^|\/)(README[^\/]*|CHANGELOG[^\/]*)$/) return "product"
    if (p ~ /^docs\//) return "product"
    # everything else is source
    return "architecture"
  }
  $1 ~ /^R/ {
    if ($1 == "R100") { renames++; next }
    p = $3
    if (p ~ /^\.qa\//) next   # the QA knowledge base is not project source
    cat = category(p)
    files[cat] = files[cat] p "\n"; n[cat]++; total++
    next
  }
  $1 ~ /^[AMDT]/ {
    p = $2
    if (p ~ /^\.qa\//) next   # the QA knowledge base is not project source
    cat = category(p)
    prefix = ($1 == "D") ? "(deleted) " : ""
    files[cat] = files[cat] prefix p "\n"; n[cat]++; total++
    next
  }
  END {
    printf "TOTAL\t%d\n", total + 0
    printf "RENAMES\t%d\n", renames + 0
    for (cat in files) {
      printf "CAT\t%s\t%d\n", cat, n[cat]
      m = split(files[cat], arr, "\n")
      for (i = 1; i <= m; i++) if (arr[i] != "") printf "FILE\t%s\t%s\n", cat, arr[i]
    }
  }
')"

total_files="$(printf '%s\n' "$classify" | awk -F'\t' '$1=="TOTAL"{print $2}')"
pure_renames="$(printf '%s\n' "$classify" | awk -F'\t' '$1=="RENAMES"{print $2}')"
commits_count="$(git rev-list --count "$BASELINE..$HEAD_SHA" 2>/dev/null || echo 0)"

if [ "${total_files:-0}" -eq 0 ]; then
  print_summary "$BASELINE" "$commits_count" 0 "${pure_renames:-0}" "unchanged" "none"
  exit 0
fi

toolchain_changed="unchanged"
if printf '%s\n' "$classify" | grep -q $'^CAT\tdependencies\t'; then
  toolchain_changed="changed"
fi

# Commit log shared by every ticket (intent context for tech-writers)
COMMIT_LOG="$(git log --oneline --no-decorate "$BASELINE..$HEAD_SHA" | head -"$MAX_COMMITS_IN_LOG")"
commits_truncated=""
if [ "$commits_count" -gt "$MAX_COMMITS_IN_LOG" ]; then
  commits_truncated="(showing $MAX_COMMITS_IN_LOG of $commits_count commits)"
fi

mkdir -p "$TICKETS_DIR"
tickets=""

write_ticket() {
  # Args: category target_index extra_instructions
  local cat="$1" target="$2" extra="$3"
  local ticket="$TICKETS_DIR/delta-$cat.md"
  local cat_title
  cat_title="$(printf '%s' "$cat" | awk '{ print toupper(substr($0,1,1)) substr($0,2) }')"
  local file_count
  file_count="$(printf '%s\n' "$classify" | awk -F'\t' -v c="$cat" '$1=="CAT" && $2==c {print $3}')"
  {
    printf '# %s Delta Update\n\n' "$cat_title"
    printf '## Target\n`%s`\n\n' "$target"
    printf '## Context\n\n'
    printf 'This project was already onboarded; the knowledge base reflects commit `%s`.\n' "$BASELINE"
    printf 'The tree has since moved to `%s` (%s commit(s)). Update the target file to\n' "$HEAD_SHA" "$commits_count"
    printf 'reflect the changes below — do NOT rewrite it from scratch; preserve still-valid\n'
    printf 'knowledge and revise only what the delta invalidates or adds.\n\n'
    printf '### Commits in delta %s\n\n```\n%s\n```\n\n' "$commits_truncated" "$COMMIT_LOG"
    printf '### Changed files in this category (%s)\n\n```\n' "$file_count"
    printf '%s\n' "$classify" | awk -F'\t' -v c="$cat" '$1=="FILE" && $2==c {print $3}' | head -"$MAX_FILES_PER_TICKET"
    if [ "${file_count:-0}" -gt "$MAX_FILES_PER_TICKET" ]; then
      printf '... and %d more (run: git diff --name-status %s..%s)\n' \
        "$(( file_count - MAX_FILES_PER_TICKET ))" "$BASELINE" "$HEAD_SHA"
    fi
    printf '```\n\n'
    printf '## Instructions\n\n'
    printf 'Complete every step below. Do not skip any. Each step is mandatory.\n\n'
    printf -- '- [ ] **Read the current target file** — know what the knowledge base already claims before changing it\n'
    printf -- '- [ ] **Read the changed files above** (and `git log` / `git show` for intent where the diff alone is unclear)\n'
    printf '%s\n' "$extra"
    printf -- '- [ ] **Update the target file in place** — revise invalidated sections, add new ones, delete claims about removed code. Keep the existing section structure\n'
  } > "$ticket"
  tickets="$tickets delta-$cat.md"
}

for cat in product architecture dependencies testing; do
  printf '%s\n' "$classify" | grep -q $'^CAT\t'"$cat"$'\t' || continue
  case "$cat" in
    product)
      write_ticket product ".qa/knowledge/product/index.md" \
"- [ ] **Identify user-facing changes** — new features, changed flows, removed capabilities; check README/CHANGELOG/docs diffs for what the project now claims to do
- [ ] **Update critical paths and domain considerations** if the delta introduces new user flows or integrations" ;;
    architecture)
      write_ticket architecture ".qa/knowledge/architecture/index.md" \
"- [ ] **Map new/moved modules** — new directories, new entry points, changed component boundaries
- [ ] **Re-trace data flows touched by the delta** — only the affected flows, not the whole system
- [ ] **Update the critical-paths section** if the delta touches money, auth, permissions, or data integrity code" ;;
    dependencies)
      write_ticket dependencies ".qa/knowledge/dependencies/index.md" \
"- [ ] **Diff the package manifests/lockfiles** — added, removed, and version-bumped dependencies
- [ ] **Flag new critical dependencies** — crypto, auth, networking, database, serialization
- [ ] **Update external services** if config/CI changes point at new infrastructure" ;;
    testing)
      write_ticket testing ".qa/knowledge/testing/index.md" \
"- [ ] **Read the new/changed test files** — new patterns, new fixtures, new frameworks or runners
- [ ] **Update coverage gaps** — code added in this delta with no accompanying tests is a new gap; gaps closed by new tests come off the list" ;;
  esac
done

if [ -z "$tickets" ]; then tickets=" none"; fi
print_summary "$BASELINE" "$commits_count" "$total_files" "${pure_renames:-0}" "$toolchain_changed" "${tickets# }"
exit 0
