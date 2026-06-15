#!/usr/bin/env bash
# run.sh — fixture-based integration tests for qa-migrate-annotations.
#
# For each directory under tests/fixtures/<scenario>/, this:
#   1. Creates a tmpdir as a fresh git repo (with a deterministic identity)
#   2. Copies <scenario>/before/   → <tmpdir>/   (and `git add . && git commit`)
#   3. Copies <scenario>/snapshot/ → <tmpdir>/.qa/annotations-snapshot/
#   4. Copies the fixture's manifest.json or generates one
#   5. Runs <scenario>/prep.sh in tmpdir if it exists (e.g. git mv for rename fixtures)
#   6. Runs scripts/migrate.sh in tmpdir
#   7. diff -ru <tmpdir>/<source-files> <scenario>/expected/after/<source-files>
#   8. If <scenario>/expected/ticket-pattern.txt exists, grep each line of it against
#      the produced .qa/tickets/migration-*.md (substring match per line)
#
# Usage:
#   tests/run.sh                # run all scenarios
#   tests/run.sh <scenario>     # run one scenario by directory name
#
# Exit codes:
#   0 — all selected scenarios passed
#   1 — at least one scenario failed
#   2 — invoked incorrectly

set -u

# Resolve repo root from this script's location: tests/qa/migrate-annotations/run.sh
# is 3 levels deep under the repo root.
TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$TESTS_DIR/../../.." && pwd)"
SKILL_DIR="$REPO_ROOT/plugins/qa/skills/migrate-annotations"
MIGRATE="$SKILL_DIR/scripts/migrate.sh"
FIXTURES="$TESTS_DIR/fixtures"

if [ ! -x "$MIGRATE" ]; then
  echo "error: $MIGRATE not executable" >&2
  exit 2
fi

run_scenario() {
  local name="$1"
  local fixture="$FIXTURES/$name"
  local tmp; tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN

  # Step 1: init git repo with deterministic identity
  ( cd "$tmp" \
    && git init -q -b main \
    && git config user.email "test@example.com" \
    && git config user.name "Test" )

  # Step 2: copy before/ → tmpdir and commit
  if [ -d "$fixture/before" ]; then
    cp -R "$fixture/before/." "$tmp/"
    ( cd "$tmp" && git add . && git commit -q -m "before state" )
  fi

  # Step 3: copy snapshot/ → tmpdir/.qa/annotations-snapshot/
  mkdir -p "$tmp/.qa/annotations-snapshot"
  if [ -d "$fixture/snapshot" ]; then
    cp -R "$fixture/snapshot/." "$tmp/.qa/annotations-snapshot/"
  fi

  # Step 4: manifest — copy if provided, otherwise generate a minimal one
  if [ -f "$fixture/manifest.json" ]; then
    cp "$fixture/manifest.json" "$tmp/.qa/annotations-snapshot/manifest.json"
  elif [ ! -f "$tmp/.qa/annotations-snapshot/manifest.json" ]; then
    local head; head="$(cd "$tmp" && git rev-parse HEAD 2>/dev/null || echo null)"
    local files; files="$(cd "$tmp/.qa/annotations-snapshot" && find . -type f -not -name manifest.json | sed 's|^\./||' | awk 'BEGIN{printf "["} NR>1{printf ","} {printf "\"%s\"", $0} END{print "]"}')"
    printf '{"created_at":"2026-06-08T00:00:00Z","scope":".","git_head":"%s","files":%s}\n' "$head" "$files" > "$tmp/.qa/annotations-snapshot/manifest.json"
  fi

  # Step 5: optional prep.sh
  if [ -x "$fixture/prep.sh" ]; then
    ( cd "$tmp" && "$fixture/prep.sh" )
  fi

  # Step 6: run migration
  ( cd "$tmp" && "$MIGRATE" >/dev/null 2>&1 ) || true

  # Step 7: diff source files against expected/after/
  local fail=0
  if [ -d "$fixture/expected/after" ]; then
    # compare only files present in expected/after — leaves .qa/ etc untouched in the diff
    local f rel
    while IFS= read -r f; do
      rel="${f#$fixture/expected/after/}"
      if ! diff -q "$f" "$tmp/$rel" >/dev/null 2>&1; then
        echo "FAIL [$name] source mismatch at $rel"
        diff -u "$f" "$tmp/$rel" || true
        fail=1
      fi
    done < <(find "$fixture/expected/after" -type f)
  fi

  # Step 8: optional ticket-pattern check
  if [ -f "$fixture/expected/ticket-pattern.txt" ]; then
    local ticket; ticket="$(ls "$tmp/.qa/tickets/migration-"*.md 2>/dev/null | head -1)"
    if [ -z "$ticket" ]; then
      echo "FAIL [$name] expected migration ticket, none produced"
      fail=1
    else
      local line
      while IFS= read -r line; do
        [ -z "$line" ] && continue
        if ! grep -qF "$line" "$ticket"; then
          echo "FAIL [$name] ticket missing pattern: $line"
          fail=1
        fi
      done < "$fixture/expected/ticket-pattern.txt"
    fi
  fi

  if [ "$fail" -eq 0 ]; then
    echo "PASS [$name]"
    return 0
  fi
  return 1
}

select="${1:-}"
total=0
passed=0
for dir in "$FIXTURES"/*/; do
  [ -d "$dir" ] || continue
  name="$(basename "$dir")"
  if [ -n "$select" ] && [ "$name" != "$select" ]; then continue; fi
  total=$(( total + 1 ))
  if run_scenario "$name"; then
    passed=$(( passed + 1 ))
  fi
done

echo "---"
echo "$passed/$total scenarios passed"
[ "$passed" -eq "$total" ]
