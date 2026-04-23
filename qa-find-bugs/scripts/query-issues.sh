#!/usr/bin/env bash
# query-issues.sh — list issue files in .qa/issues/ by YAML frontmatter status.
#
# Usage:
#   scripts/query-issues.sh              # prints "<path>\t<status>" for every issue
#   scripts/query-issues.sh <status>     # prints only paths whose status equals <status>
#   scripts/query-issues.sh --counts     # prints "<status>\t<count>" summary
#
# Exit codes:
#   0 — success (including "no issues found")
#   1 — .qa/issues/ missing or bad arguments
#
# Status values used by the pipeline:
#   suspected | reproduced | can't-reproduce | known | confirmed | challenged

set -euo pipefail

ISSUES_DIR=".qa/issues"

if [ ! -d "$ISSUES_DIR" ]; then
  echo "error: $ISSUES_DIR not found (run from project root)" >&2
  exit 1
fi

mode="list"
filter=""
case "${1:-}" in
  "")         mode="all" ;;
  --counts)   mode="counts" ;;
  --help|-h)  sed -n '2,12p' "$0"; exit 0 ;;
  -*)         echo "error: unknown flag $1" >&2; exit 1 ;;
  *)          mode="filter"; filter="$1" ;;
esac

extract_status() {
  awk '
    /^---[[:space:]]*$/ { c++; if (c == 2) exit; next }
    c == 1 && /^status:/ {
      sub(/^status:[[:space:]]*/, "")
      gsub(/^["'"'"']|["'"'"'][[:space:]]*$|[[:space:]]+$/, "")
      print
      exit
    }
  ' "$1"
}

shopt -s nullglob
files=( "$ISSUES_DIR"/*.md )

if [ "$mode" = "counts" ]; then
  declare -A counts=()
  if [ "${#files[@]}" -gt 0 ]; then
    for f in "${files[@]}"; do
      s=$(extract_status "$f")
      [ -n "$s" ] || s="(no-status)"
      counts[$s]=$(( ${counts[$s]:-0} + 1 ))
    done
  fi
  for s in "${!counts[@]}"; do
    printf "%s\t%s\n" "$s" "${counts[$s]}"
  done | sort
  exit 0
fi

if [ "${#files[@]}" -gt 0 ]; then
  for f in "${files[@]}"; do
    s=$(extract_status "$f")
    case "$mode" in
      all)    printf "%s\t%s\n" "$f" "$s" ;;
      filter) if [ "$s" = "$filter" ]; then printf "%s\n" "$f"; fi ;;
    esac
  done
fi

exit 0
