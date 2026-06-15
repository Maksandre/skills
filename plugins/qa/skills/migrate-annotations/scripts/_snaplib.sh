#!/usr/bin/env bash
# _snaplib.sh — shared helpers for the multi-snapshot annotation store.
#
# Sourced by snapshot.sh, list.sh and migrate.sh. Not meant to run on its own.
#
# Layout:
#   .qa/annotations-snapshots/<id>/manifest.json   one dir per snapshot, never overwritten
#   .qa/annotations-snapshots/<id>/<rel-path>      verbatim copies of annotated files
#
# <id> is "<unix-ts>-<short-sha>" (or "<unix-ts>-nogit" outside a git repo).
# A pre-multi-snapshot single ".qa/annotations-snapshot/" is adopted as "0-legacy".

SNAP_ROOT=".qa/annotations-snapshots"
LEGACY_DIR=".qa/annotations-snapshot"

# Annotation-line regex (matches @qa-review: and @qa-review-stale: in a comment context).
ANNO_REGEX='^[[:space:]]*(#+|//+|--+|;+|/\*+|\*+)[^\n]*@qa-review[A-Za-z0-9_-]*:'

# adopt_legacy — one-time migration of the old single-snapshot layout into the
# new store as id "0-legacy" so existing projects keep their baseline. The "0-"
# prefix sorts it oldest. No-op if there is no legacy dir or it was already moved.
adopt_legacy() {
  if [ -f "$LEGACY_DIR/manifest.json" ] && [ ! -d "$SNAP_ROOT/0-legacy" ]; then
    mkdir -p "$SNAP_ROOT"
    mv "$LEGACY_DIR" "$SNAP_ROOT/0-legacy"
  fi
}

# manifest_field <manifest> <key> — echo a top-level quoted-string field value.
manifest_field() {
  awk -F'"' -v k="$2" '$0 ~ "\""k"\"[[:space:]]*:" { print $4; exit }' "$1"
}

# manifest_num <manifest> <key> — echo a top-level numeric field value (or empty).
manifest_num() {
  awk -v k="$2" '
    $0 ~ "\""k"\"[[:space:]]*:" { v=$0; sub(/.*:[[:space:]]*/,"",v); gsub(/[^0-9].*/,"",v); print v; exit }
  ' "$1"
}

# manifest_git_head <manifest> — echo the git_head sha, or empty if null/missing.
manifest_git_head() {
  awk -F'"' '/"git_head"[[:space:]]*:/ { for (i=1;i<=NF;i++) if ($i ~ /^[0-9a-f]{7,40}$/){print $i; exit} }' "$1"
}

# manifest_files <manifest> — echo each path in the "files" array, one per line.
manifest_files() {
  awk '
    /"files"[[:space:]]*:/ { capture=1; sub(/.*"files"[[:space:]]*:/, "") }
    capture {
      while (match($0, /"[^"]+"/)) {
        s = substr($0, RSTART+1, RLENGTH-2)
        if (s != "files") print s
        $0 = substr($0, RSTART+RLENGTH)
      }
      if (index($0,"]")) capture=0
    }
  ' "$1"
}

# json_escape <string> — minimal JSON string escaping (backslash + double-quote).
json_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}
