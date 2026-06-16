#!/usr/bin/env bash
# validate-annotations.sh — list source files in scope that lack a file-level
# `@qa-review-file:` annotation.
#
# This is the annotation-coverage gate for the qa-find-bugs explorer. By the end
# of a run, every source file in scope MUST carry exactly one top-of-file
# `@qa-review-file:` line — the explorer's terminal certificate followed by a
# free-text comment (written ONLY by the explorer, and only once a file is
# genuinely done — see agents/references/qa-review-annotations.md). A file with no
# such line was never certified; this script surfaces it. The explorer may not
# return `No new targets` until this script reports zero unannotated files.
#
# It is intentionally LANGUAGE-AGNOSTIC: it only checks for the presence of the
# marker string, never the file's function structure. That makes it correct for
# any language (TS, Rust, Solidity, Move, Go, Python, …) — function-level
# coverage is the bug-finder's job and is tracked by the per-function
# `@qa-review:` forms, not by this script.
#
# A file counts as annotated if it contains, anywhere, the marker prefix:
#     @qa-review-file:           (canonical, written by the explorer)
#     @qa-review-stale-file:     (migration-flagged variant, still counts)
# Only the prefix is matched — the comment after it is free text, not validated.
#
# Scope:
#   One or more paths (files or directories), comma- or space-separated.
#   Defaults to the current directory when omitted.
#
# Source files are matched by extension (see SRC_EXT below) and these directories
# are pruned: .git node_modules .qa dist build out coverage .next .turbo vendor
# (override the prune list with OPENCLAW_QA_PRUNE_DIRS="a b c").
#
# Usage:
#   scripts/validate-annotations.sh                       # scan ./, list unannotated
#   scripts/validate-annotations.sh src/secrets           # scan one dir
#   scripts/validate-annotations.sh a.ts,b/,c.rs          # scan a list
#   scripts/validate-annotations.sh --json src/           # machine-readable
#   scripts/validate-annotations.sh --counts src/         # one-line summary only
#   scripts/validate-annotations.sh --help
#
# Output (default mode): one unannotated file path per line, then a summary line
#   to stderr ("N unannotated of M source files in scope").
#
# Exit codes:
#   0 — every source file in scope carries a file-level annotation (gate CLEAN)
#   1 — one or more source files lack the annotation (work remains)
#   2 — invoked incorrectly / a provided path does not exist

set -u

# Source-file extensions we consider "code" worth a review-coverage decision.
SRC_EXT="ts tsx js jsx mjs cjs cts mts sol rs move go py java kt kts scala swift \
rb php c h cc hh cpp hpp cxx hxx cs m mm dart ex exs erl lua vue svelte sh bash zsh"

PRUNE_DIRS="${OPENCLAW_QA_PRUNE_DIRS:-.git node_modules .qa dist build out coverage .next .turbo vendor}"

MARKER='@qa-review-file:|@qa-review-stale-file:'

mode="list"
args=()
for a in "$@"; do
  case "$a" in
    --help|-h)  sed -n '2,46p' "$0"; exit 0 ;;
    --json)     mode="json" ;;
    --counts)   mode="counts" ;;
    -*)         echo "error: unknown flag $a" >&2; exit 2 ;;
    *)          args+=("$a") ;;
  esac
done

# Default scope is the current directory.
[ "${#args[@]}" -gt 0 ] || args=(".")

# Split args on commas and whitespace into a clean path list; validate existence.
paths=()
for raw in "${args[@]}"; do
  IFS=', ' read -r -a parts <<< "$raw"
  for p in "${parts[@]}"; do
    [ -n "$p" ] || continue
    if [ ! -e "$p" ]; then
      echo "error: path does not exist: $p" >&2
      exit 2
    fi
    paths+=("$p")
  done
done

# Build the find predicate: -name '*.ext' -o -name '*.ext' ...
ext_pred=()
for e in $SRC_EXT; do
  ext_pred+=(-o -iname "*.$e")
done
# Drop the leading -o
ext_pred=("${ext_pred[@]:1}")

# Build the prune predicate for directory names.
prune_pred=()
for d in $PRUNE_DIRS; do
  prune_pred+=(-o -name "$d")
done
prune_pred=("${prune_pred[@]:1}")

# Enumerate candidate source files across every scope path.
collect_files() {
  for p in "${paths[@]}"; do
    if [ -f "$p" ]; then
      printf "%s\n" "$p"
    else
      find "$p" \( -type d \( "${prune_pred[@]}" \) -prune \) -o \
        \( -type f \( "${ext_pred[@]}" \) -print \)
    fi
  done | LC_ALL=C sort -u
}

total=0
unannotated=()
while IFS= read -r f; do
  [ -n "$f" ] || continue
  total=$(( total + 1 ))
  # -I skips binary; -E for the alternation; -q for quiet presence test.
  if ! grep -IqE "$MARKER" "$f" 2>/dev/null; then
    unannotated+=("$f")
  fi
done < <(collect_files)

count="${#unannotated[@]}"

case "$mode" in
  json)
    printf '{"unannotated":['
    # Guard empty-array expansion (set -u on bash 3.2 errors otherwise).
    if [ "$count" -gt 0 ]; then
      for i in "${!unannotated[@]}"; do
        [ "$i" -gt 0 ] && printf ','
        # Escape backslashes and double-quotes for valid JSON.
        esc=${unannotated[$i]//\\/\\\\}
        esc=${esc//\"/\\\"}
        printf '"%s"' "$esc"
      done
    fi
    printf '],"count":%s,"total":%s}\n' "$count" "$total"
    ;;
  counts)
    printf "%s unannotated of %s source files in scope\n" "$count" "$total"
    ;;
  *)
    if [ "$count" -gt 0 ]; then
      for f in "${unannotated[@]}"; do
        printf "%s\n" "$f"
      done
    fi
    printf "%s unannotated of %s source files in scope\n" "$count" "$total" >&2
    ;;
esac

[ "$count" -eq 0 ] && exit 0
exit 1
