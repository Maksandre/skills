#!/usr/bin/env bash
# list.sh — print available annotation snapshots as a table, newest first.
#
# Reads every .qa/annotations-snapshots/<id>/manifest.json and prints one row per
# snapshot so qa-migrate-annotations can show the user what they're choosing between.
#
# Usage:
#   scripts/list.sh           # run from project root
#   scripts/list.sh --help
#
# Columns: ID  CREATED  BRANCH  HEAD  SCOPE  FILES  ANNOS
# Exit codes: 0 always (prints "no snapshots found" when the store is empty).

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/_snaplib.sh"

case "${1:-}" in
  --help|-h) sed -n '2,13p' "$0"; exit 0 ;;
esac

adopt_legacy

if [ ! -d "$SNAP_ROOT" ] || [ -z "$(ls -A "$SNAP_ROOT" 2>/dev/null)" ]; then
  echo "no snapshots found"
  exit 0
fi

{
  printf '%-22s\t%-25s\t%-22s\t%-10s\t%-10s\t%s\t%s\n' \
    ID CREATED BRANCH HEAD SCOPE FILES ANNOS
  for d in "$SNAP_ROOT"/*/; do
    m="${d%/}/manifest.json"
    [ -f "$m" ] || continue
    id="$(basename "${d%/}")"
    created="$(manifest_field "$m" created_at)"; [ -n "$created" ] || created="-"
    branch="$(manifest_field "$m" branch)";     [ -n "$branch" ]  || branch="-"
    scope="$(manifest_field "$m" scope)";       [ -n "$scope" ]   || scope="-"
    head="$(manifest_git_head "$m")"; head="${head:0:10}"; [ -n "$head" ] || head="-"
    files="$(manifest_num "$m" file_count)"
    [ -n "$files" ] || files="$(manifest_files "$m" | grep -c . || echo 0)"
    annos="$(manifest_num "$m" annotation_count)"; [ -n "$annos" ] || annos="-"
    printf '%-22s\t%-25s\t%-22s\t%-10s\t%-10s\t%s\t%s\n' \
      "$id" "$created" "$branch" "$head" "$scope" "$files" "$annos"
  done
} | { read -r header; printf '%s\n' "$header"; sort -t'-' -k1,1nr; }
