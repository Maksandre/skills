#!/usr/bin/env bash
# migrate-issues.sh — one-shot migration of legacy .qa/issues/*.md into
# severity subdirectories (high/, medium/, low/, invalid/).
#
# For each .md file directly under .qa/issues/:
#   - Read `status:` and `severity:` from YAML frontmatter.
#   - Target directory:
#       status == "can't-reproduce"         → .qa/issues/invalid/
#       severity in {high, medium, low}     → .qa/issues/<severity>/
#       anything else                       → printed as a warning, NOT moved
#   - Move the file with `git mv` if the file is tracked, else plain `mv`.
#
# Usage:
#   scripts/migrate-issues.sh [--dry-run]
#
# Run from the project root.
# Safe to re-run: already-migrated files (inside a severity subdir) are ignored.

set -euo pipefail

ISSUES_DIR=".qa/issues"
dry=0
case "${1:-}" in
  "")           ;;
  --dry-run|-n) dry=1 ;;
  --help|-h)    sed -n '2,17p' "$0"; exit 0 ;;
  *)            echo "error: unknown flag $1" >&2; exit 1 ;;
esac

if [ ! -d "$ISSUES_DIR" ]; then
  echo "error: $ISSUES_DIR not found (run from project root)" >&2
  exit 1
fi

extract_field() {
  local file="$1" field="$2"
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

is_tracked() {
  git ls-files --error-unmatch "$1" >/dev/null 2>&1
}

do_mv() {
  local src="$1" dst="$2"
  if [ "$dry" -eq 1 ]; then
    printf "DRY: mv %s → %s\n" "$src" "$dst"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  if is_tracked "$src"; then
    git mv "$src" "$dst"
  else
    mv "$src" "$dst"
  fi
  printf "moved %s → %s\n" "$src" "$dst"
}

shopt -s nullglob
moved=0
skipped=0
warned=0

for f in "$ISSUES_DIR"/*.md; do
  [ -e "$f" ] || continue
  status=$(extract_field "$f" status)
  severity=$(extract_field "$f" severity)

  target_dir=""
  if [ "$status" = "can't-reproduce" ]; then
    target_dir="$ISSUES_DIR/invalid"
  else
    case "$severity" in
      high|medium|low) target_dir="$ISSUES_DIR/$severity" ;;
      "")              printf "WARN: %s — missing severity (status=%s), skipping\n" "$f" "$status" >&2
                       warned=$(( warned + 1 ))
                       continue
                       ;;
      *)               printf "WARN: %s — unknown severity '%s' (status=%s), skipping\n" "$f" "$severity" "$status" >&2
                       warned=$(( warned + 1 ))
                       continue
                       ;;
    esac
  fi

  dst="$target_dir/$(basename "$f")"
  if [ "$f" = "$dst" ]; then
    skipped=$(( skipped + 1 ))
    continue
  fi
  do_mv "$f" "$dst"
  moved=$(( moved + 1 ))
done

printf "\nSummary: moved=%d  skipped=%d  warned=%d  dry_run=%d\n" \
  "$moved" "$skipped" "$warned" "$dry"
