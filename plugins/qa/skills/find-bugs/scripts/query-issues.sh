#!/usr/bin/env bash
# query-issues.sh — list issue files in .qa/issues/ organised by severity subdir.
#
# Directory layout expected:
#   .qa/issues/critical/bug-<timestamp>-<slug>.md
#   .qa/issues/high/bug-<timestamp>-<slug>.md
#   .qa/issues/medium/bug-<timestamp>-<slug>.md
#   .qa/issues/low/bug-<timestamp>-<slug>.md
#   .qa/issues/invalid/bug-<timestamp>-<slug>.md   # non-reproducible
#
# Legacy files directly under .qa/issues/*.md are also scanned for back-compat;
# their severity is read from the YAML frontmatter.
#
# Usage:
#   scripts/query-issues.sh                           # <path>\t<status>\t<severity>
#   scripts/query-issues.sh <status>                  # paths with that status (any severity)
#   scripts/query-issues.sh <status> <sev1,sev2,...>  # paths with that status and one of those severities
#   scripts/query-issues.sh --counts                  # "<severity>/<status>\t<count>" summary
#   scripts/query-issues.sh --help
#
# Status values:
#   suspected | reproduced | can't-reproduce | known | confirmed | challenged | out-of-scope
# Severity values:
#   critical | high | medium | low | invalid | (no-severity)
#
# Exit codes:
#   0 — success (including "no issues found")
#   1 — .qa/issues/ missing or bad arguments

set -euo pipefail

ISSUES_DIR=".qa/issues"

if [ ! -d "$ISSUES_DIR" ]; then
  echo "error: $ISSUES_DIR not found (run from project root)" >&2
  exit 1
fi

mode="list"
status_filter=""
severity_filter=""

case "${1:-}" in
  "")         mode="all" ;;
  --counts)   mode="counts" ;;
  --help|-h)  sed -n '2,26p' "$0"; exit 0 ;;
  -*)         echo "error: unknown flag $1" >&2; exit 1 ;;
  *)          mode="filter"; status_filter="$1"
              if [ -n "${2:-}" ]; then
                severity_filter="$2"
              fi
              ;;
esac

extract_field() {
  local file="$1"
  local field="$2"
  awk -v field="$field" '
    /^---[[:space:]]*$/ { c++; if (c == 2) exit; next }
    c == 1 && $0 ~ "^" field ":" {
      sub("^" field ":[[:space:]]*", "")
      gsub(/^["'"'"']|["'"'"'][[:space:]]*$|[[:space:]]+$/, "")
      print
      exit
    }
  ' "$file"
}

severity_for() {
  local file="$1"
  local parent
  parent=$(basename "$(dirname "$file")")
  case "$parent" in
    critical|high|medium|low|invalid) printf "%s" "$parent" ;;
    issues)
      local s
      s=$(extract_field "$file" severity)
      [ -n "$s" ] || s="(no-severity)"
      printf "%s" "$s"
      ;;
    *) printf "(no-severity)" ;;
  esac
}

# Is $1 a member of the comma-separated list $2? Empty list = match everything.
severity_allowed() {
  local sev="$1" list="$2"
  [ -z "$list" ] && return 0
  case ",$list," in
    *,"$sev",*) return 0 ;;
  esac
  return 1
}

# Collect files: severity subdirs first, then legacy root-level .md files.
shopt -s nullglob
files=()
for sub in critical high medium low invalid; do
  for f in "$ISSUES_DIR/$sub"/*.md; do
    files+=("$f")
  done
done
for f in "$ISSUES_DIR"/*.md; do
  files+=("$f")
done
shopt -u nullglob

# --counts: emit "<severity>/<status>" lines and collapse via sort|uniq -c.
if [ "$mode" = "counts" ]; then
  for f in "${files[@]}"; do
    s=$(extract_field "$f" status)
    [ -n "$s" ] || s="(no-status)"
    sev=$(severity_for "$f")
    printf "%s/%s\n" "$sev" "$s"
  done | sort | uniq -c | awk '{ printf "%s\t%s\n", $2, $1 }' | sort
  exit 0
fi

# Normalise severity filter (strip spaces).
if [ -n "$severity_filter" ]; then
  severity_filter=$(printf "%s" "$severity_filter" | tr -d '[:space:]')
fi

for f in "${files[@]}"; do
  s=$(extract_field "$f" status)
  sev=$(severity_for "$f")

  if [ "$mode" = "all" ]; then
    printf "%s\t%s\t%s\n" "$f" "$s" "$sev"
    continue
  fi

  # mode = filter
  [ "$s" = "$status_filter" ] || continue
  severity_allowed "$sev" "$severity_filter" || continue
  printf "%s\n" "$f"
done

exit 0
