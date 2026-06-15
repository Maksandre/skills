#!/usr/bin/env bash
# Clone a GitHub URL at its pinned ref and extract the in-scope path into <dest>.
# Usage: ./fetch-github-scope.sh <github_url> <dest_dir>
#
# Accepts URLs of these forms:
#   https://github.com/<owner>/<repo>
#   https://github.com/<owner>/<repo>/tree/<ref>[/<path>]
#   https://github.com/<owner>/<repo>/blob/<ref>/<path>
#
# Prints metadata to stdout (key=value), one per line:
#   owner=...
#   repo=...
#   ref=...               (empty if URL had no ref — default branch was used)
#   subpath=...           (empty if whole repo was extracted)
#   resolved_commit=...   (40-char hash actually checked out)

set -euo pipefail

URL="${1:?github URL required}"
DEST="${2:?destination directory required}"

PATH_PART="${URL#https://github.com/}"
PATH_PART="${PATH_PART#http://github.com/}"
PATH_PART="${PATH_PART%/}"

OWNER="$(printf '%s' "$PATH_PART" | cut -d/ -f1)"
REPO="$(printf '%s' "$PATH_PART" | cut -d/ -f2)"
REST="$(printf '%s' "$PATH_PART" | cut -d/ -f3-)"

if [ -z "$OWNER" ] || [ -z "$REPO" ]; then
  echo "Could not parse owner/repo from: $URL" >&2
  exit 1
fi

REF=""
SUBPATH=""
case "$REST" in
  tree/*|blob/*)
    REF="$(printf '%s' "$REST" | cut -d/ -f2)"
    SUBPATH="$(printf '%s' "$REST" | cut -d/ -f3-)"
    ;;
  "")
    ;;
  *)
    echo "Unrecognized GitHub URL form: $URL" >&2
    exit 1
    ;;
esac

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

CLONE_URL="https://github.com/${OWNER}/${REPO}.git"
REPO_DIR="$WORKDIR/repo"

if [ -z "$REF" ]; then
  git clone --depth 1 --quiet "$CLONE_URL" "$REPO_DIR"
elif git clone --depth 1 --branch "$REF" --quiet "$CLONE_URL" "$REPO_DIR" 2>/dev/null; then
  :
else
  # Likely a commit hash — fall back to a full clone.
  git clone --quiet "$CLONE_URL" "$REPO_DIR"
  git -C "$REPO_DIR" checkout --quiet "$REF"
fi

RESOLVED_COMMIT="$(git -C "$REPO_DIR" rev-parse HEAD)"

if [ -n "$SUBPATH" ]; then
  if [ ! -e "$REPO_DIR/$SUBPATH" ]; then
    echo "Path not found in repo at ref ${REF:-<default>}: $SUBPATH" >&2
    exit 1
  fi
fi

mkdir -p "$DEST"
if [ -n "$SUBPATH" ]; then
  git -C "$REPO_DIR" archive --format=tar HEAD "$SUBPATH" | tar -x -C "$DEST"
else
  git -C "$REPO_DIR" archive --format=tar HEAD | tar -x -C "$DEST"
fi

printf 'owner=%s\n' "$OWNER"
printf 'repo=%s\n' "$REPO"
printf 'ref=%s\n' "$REF"
printf 'subpath=%s\n' "$SUBPATH"
printf 'resolved_commit=%s\n' "$RESOLVED_COMMIT"
