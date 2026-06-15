#!/usr/bin/env bash
# snapshot.sh — append a new annotation snapshot under .qa/annotations-snapshots/<id>/.
#
# Enumerates all files under <scope-path> that contain a @qa-review[*]: line in a
# comment context, copies them verbatim into .qa/annotations-snapshots/<id>/<rel-path>,
# and writes that snapshot's manifest.json. Snapshots are NEVER overwritten — each
# call creates a new <id> = "<unix-ts>-<short-sha>", so the store accumulates a
# history of annotated states that migrate.sh can pick from.
#
# Called by:
#   - qa-find-bugs Step 6.5 (snapshot at end of a bug-find run)
#   - test fixtures
#   (migrate.sh does NOT snapshot — only find-bugs creates snapshots.)
#
# Usage:
#   scripts/snapshot.sh <scope-path>      # run from project root
#   scripts/snapshot.sh --help
#
# The annotation-line regex matches:
#   start of line, optional whitespace, a comment-marker run (#, //, --, ;, /*, *),
#   then anything, then @qa-review optionally followed by [A-Za-z0-9_-]+, then ':'.

set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/_snaplib.sh"

case "${1:-}" in
  --help|-h) sed -n '2,21p' "$0"; exit 0 ;;
  "")        echo "error: missing scope path argument" >&2; exit 2 ;;
esac

SCOPE="$1"

if [ ! -e "$SCOPE" ]; then
  echo "error: scope path '$SCOPE' does not exist" >&2
  exit 2
fi

adopt_legacy

# Normalize scope path: strip trailing slashes so grep output uses clean relative paths
SCOPE="${SCOPE%/}"

# --- git info for the manifest + snapshot id ---
if git rev-parse --git-dir >/dev/null 2>&1; then
  GIT_HEAD="$(git rev-parse HEAD 2>/dev/null || echo null)"
  SHORT_SHA="$(git rev-parse --short HEAD 2>/dev/null || echo nogit)"
  BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  SUBJECT="$(git show -s --format=%s HEAD 2>/dev/null || echo '')"
else
  GIT_HEAD="null"; SHORT_SHA="nogit"; BRANCH="unknown"; SUBJECT=""
fi
[ -n "$SHORT_SHA" ] || SHORT_SHA="nogit"

# Snapshot id and dir. Same-second + same-sha collisions just reuse that id.
SNAP_ID="$(date +%s)-${SHORT_SHA}"
SNAP_DIR="$SNAP_ROOT/$SNAP_ID"
rm -rf "$SNAP_DIR"
mkdir -p "$SNAP_DIR"

# --- Enumerate matching files. ---
# In a git repo, use `git grep --untracked` — multithreaded and .gitignore-aware,
# so we don't walk into target/, node_modules/, etc. Outside git, fall back to grep -r.
files=()
if git rev-parse --git-dir >/dev/null 2>&1; then
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    files+=("$f")
  done < <(git grep --untracked -lE "$ANNO_REGEX" -- "$SCOPE" 2>/dev/null | LC_ALL=C sort)
else
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    files+=("$f")
  done < <(grep -rlE "$ANNO_REGEX" "$SCOPE" \
    --exclude-dir=.git --exclude-dir=.local --exclude-dir=target \
    --exclude-dir=node_modules --exclude-dir=dist --exclude-dir=build \
    --exclude-dir=.cache --exclude-dir=.next --exclude-dir=__pycache__ \
    2>/dev/null | LC_ALL=C sort)
fi

# Copy each file verbatim, preserving relative directory structure under SNAP_DIR.
# Tally annotation lines for the manifest while we go.
anno_count=0
for f in "${files[@]:-}"; do
  [ -z "$f" ] && continue
  dest="$SNAP_DIR/$f"
  mkdir -p "$(dirname "$dest")"
  cp -p "$f" "$dest"
  n="$(grep -cE "$ANNO_REGEX" "$f" 2>/dev/null || true)"
  anno_count=$(( anno_count + ${n:-0} ))
done

# Format created_at — use git commit timestamp of HEAD if available for determinism
# in test environments; otherwise fall back to `date -u`. Both are ISO 8601.
if [ "$GIT_HEAD" != "null" ]; then
  CREATED_AT="$(git show -s --format=%cI "$GIT_HEAD" 2>/dev/null || date -u +%Y-%m-%dT%H:%M:%SZ)"
else
  CREATED_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
fi

SUBJECT_ESC="$(json_escape "$SUBJECT")"
BRANCH_ESC="$(json_escape "$BRANCH")"

# --- Build manifest.json ---
{
  printf '{\n'
  printf '  "id": "%s",\n' "$SNAP_ID"
  printf '  "created_at": "%s",\n' "$CREATED_AT"
  printf '  "branch": "%s",\n' "$BRANCH_ESC"
  printf '  "commit_subject": "%s",\n' "$SUBJECT_ESC"
  printf '  "scope": "%s",\n' "$SCOPE"
  if [ "$GIT_HEAD" = "null" ]; then
    printf '  "git_head": null,\n'
  else
    printf '  "git_head": "%s",\n' "$GIT_HEAD"
  fi
  printf '  "file_count": %d,\n' "${#files[@]}"
  printf '  "annotation_count": %d,\n' "$anno_count"
  printf '  "files": ['
  first=1
  for f in "${files[@]:-}"; do
    [ -z "$f" ] && continue
    if [ "$first" -eq 1 ]; then first=0; else printf ', '; fi
    printf '"%s"' "$f"
  done
  printf ']\n'
  printf '}\n'
} > "$SNAP_DIR/manifest.json"

echo "snapshot: $SNAP_ID — ${#files[@]} file(s), $anno_count annotation(s) on branch '$BRANCH' → $SNAP_DIR"
