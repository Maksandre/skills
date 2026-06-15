#!/usr/bin/env bash
# preflight.sh — verify Step 1 preconditions for the qa-find-bugs workflow.
#
# Run from the project root (the user's codebase, not the skill directory).
#
# Checks:
#   1. .qa/knowledge/toolchain/index.md exists and has content
#      (qa onboarding must have been run first)
#   2. No open human tickets in .qa/tickets/human-*.md
#
# Output (stdout, one line per check):
#   PASS: <check description>
#   FAIL: <check description> — <reason>
# Final line:
#   RESULT: CONTINUE     — all checks passed
#   RESULT: STOP         — at least one check failed
#
# Exit codes:
#   0 — all checks passed (agent may CONTINUE)
#   1 — one or more checks failed (agent must STOP)
#   2 — script invoked incorrectly
#
# Usage:
#   scripts/preflight.sh            # human-readable output
#   scripts/preflight.sh --quiet    # prints only the final RESULT line

set -u

quiet=0
case "${1:-}" in
  "")        ;;
  --quiet|-q) quiet=1 ;;
  --help|-h) sed -n '2,25p' "$0"; exit 0 ;;
  *)         echo "error: unknown flag $1" >&2; exit 2 ;;
esac

failures=0

log_pass() {
  [ "$quiet" -eq 1 ] || printf "PASS: %s\n" "$1"
}

log_fail() {
  [ "$quiet" -eq 1 ] || printf "FAIL: %s — %s\n" "$1" "$2"
  failures=$(( failures + 1 ))
}

# Check 1: toolchain index exists and has content
TOOLCHAIN_INDEX=".qa/knowledge/toolchain/index.md"
check1="toolchain index present ($TOOLCHAIN_INDEX)"
if [ ! -e "$TOOLCHAIN_INDEX" ]; then
  log_fail "$check1" "file does not exist — run qa onboarding first"
elif [ ! -f "$TOOLCHAIN_INDEX" ]; then
  log_fail "$check1" "path exists but is not a regular file"
elif [ ! -s "$TOOLCHAIN_INDEX" ]; then
  log_fail "$check1" "file is empty"
else
  log_pass "$check1"
fi

# Check 2: no open human tickets
TICKETS_DIR=".qa/tickets"
check2="no open human tickets in $TICKETS_DIR/human-*.md"
shopt -s nullglob
human_tickets=( "$TICKETS_DIR"/human-*.md )
shopt -u nullglob
if [ "${#human_tickets[@]}" -gt 0 ]; then
  reason="found ${#human_tickets[@]} open ticket(s): ${human_tickets[*]}"
  log_fail "$check2" "$reason"
else
  log_pass "$check2"
fi

if [ "$failures" -eq 0 ]; then
  echo "RESULT: CONTINUE"
  exit 0
else
  echo "RESULT: STOP ($failures check(s) failed)"
  exit 1
fi
