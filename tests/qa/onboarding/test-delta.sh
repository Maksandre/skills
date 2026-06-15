#!/usr/bin/env bash
# test-delta.sh — unit tests for onboarding scripts/delta.sh and init.sh baseline.
set -u

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$TESTS_DIR/../../.." && pwd)"
SKILL_DIR="$REPO_ROOT/plugins/qa/skills/onboarding"
DELTA="$SKILL_DIR/scripts/delta.sh"
INIT="$SKILL_DIR/scripts/init.sh"

fails=0
fail() { echo "FAIL: $1"; fails=$(( fails + 1 )); }
pass() { echo "PASS: $1"; }

new_repo() {
  local d; d="$(mktemp -d)"
  ( cd "$d" && git init -q -b main \
    && git config user.email t@t && git config user.name T ) >/dev/null
  echo "$d"
}

# --- 1. init.sh writes last_onboarded_head ---
repo="$(new_repo)"
( cd "$repo" && echo hi > a.txt && git add . && git commit -qm init )
( cd "$repo" && bash "$INIT" . ) >/dev/null
head_sha="$(cd "$repo" && git rev-parse HEAD)"
if grep -q "\"last_onboarded_head\": \"$head_sha\"" "$repo/.qa/config.json"; then
  pass "init.sh records last_onboarded_head"
else
  fail "init.sh did not record last_onboarded_head"; cat "$repo/.qa/config.json"
fi

# --- 2. baseline == HEAD → up to date, no tickets ---
out="$(cd "$repo" && "$DELTA")"
if echo "$out" | grep -q 'tickets:          none' && echo "$out" | grep -q 'commits:          0'; then
  pass "baseline == HEAD → no tickets"
else
  fail "baseline == HEAD should produce no tickets"; echo "$out"
fi

# --- 3. mixed delta → correct categories, .qa/ excluded ---
( cd "$repo" \
  && mkdir -p src tests docs \
  && echo 'def f(): pass' > src/core.py \
  && echo '{"dep":1}' > package.json \
  && echo 'def test_f(): pass' > tests/test_core.py \
  && echo '# doc' > docs/guide.md \
  && echo 'note' > .qa/knowledge/product/index.md \
  && git add . && git commit -qm 'feat: everything' )
out="$(cd "$repo" && "$DELTA")"
for t in delta-architecture.md delta-dependencies.md delta-testing.md delta-product.md; do
  if [ ! -f "$repo/.qa/tickets/$t" ]; then fail "mixed delta: missing $t"; fi
done
if echo "$out" | grep -q 'toolchain:        changed'; then
  pass "mixed delta: toolchain flagged changed"
else
  fail "mixed delta: toolchain should be changed"; echo "$out"
fi
# The committed .qa/knowledge/product/index.md must not be classified as a
# changed source file (Target headers legitimately mention .qa/ paths).
if grep -q '\.qa/knowledge/product/index.md' "$repo/.qa/tickets/delta-architecture.md"; then
  fail ".qa/ paths leaked into delta tickets"
else
  pass ".qa/ paths excluded from delta"
fi
if grep -q 'src/core.py' "$repo/.qa/tickets/delta-architecture.md" \
   && grep -q 'package.json' "$repo/.qa/tickets/delta-dependencies.md" \
   && grep -q 'tests/test_core.py' "$repo/.qa/tickets/delta-testing.md" \
   && grep -q 'docs/guide.md' "$repo/.qa/tickets/delta-product.md"; then
  pass "mixed delta: files classified into correct categories"
else
  fail "mixed delta: misclassified files"
fi
if grep -q 'feat: everything' "$repo/.qa/tickets/delta-architecture.md"; then
  pass "delta ticket carries commit log"
else
  fail "delta ticket missing commit log"
fi

# --- 4. --record updates baseline; repeat run → up to date ---
( cd "$repo" && "$DELTA" --record ) >/dev/null
rm -f "$repo/.qa/tickets/"delta-*.md
out="$(cd "$repo" && "$DELTA")"
if echo "$out" | grep -q 'tickets:          none'; then
  pass "--record resets baseline (next delta empty)"
else
  fail "--record did not reset baseline"; echo "$out"
fi

# --- 5. pure rename only → excluded, no tickets ---
( cd "$repo" && git mv src/core.py src/renamed.py && git commit -qm 'rename only' )
out="$(cd "$repo" && "$DELTA")"
if echo "$out" | grep -q 'pure renames:     1' && echo "$out" | grep -q 'tickets:          none'; then
  pass "pure rename excluded, no tickets"
else
  fail "pure rename handling wrong"; echo "$out"
fi
( cd "$repo" && "$DELTA" --record ) >/dev/null

# --- 6. legacy config without last_onboarded_head → none; --record adds key ---
printf '{\n  "branch": "main"\n}\n' > "$repo/.qa/config.json"
out="$(cd "$repo" && "$DELTA")"
if echo "$out" | grep -q 'baseline:         none'; then
  pass "legacy config → baseline none"
else
  fail "legacy config should report baseline none"; echo "$out"
fi
( cd "$repo" && "$DELTA" --record ) >/dev/null
head_sha="$(cd "$repo" && git rev-parse HEAD)"
if grep -q "\"last_onboarded_head\": \"$head_sha\"" "$repo/.qa/config.json" \
   && grep -q '"branch": "main"' "$repo/.qa/config.json"; then
  pass "--record adds key to legacy config"
else
  fail "--record on legacy config broken"; cat "$repo/.qa/config.json"
fi

# --- 7. baseline sha not in repo → warns, no tickets ---
printf '{\n  "branch": "main",\n  "last_onboarded_head": "deadbeefdeadbeefdeadbeefdeadbeefdeadbeef"\n}\n' > "$repo/.qa/config.json"
out="$(cd "$repo" && "$DELTA")"
if echo "$out" | grep -q 'not in this repository' && echo "$out" | grep -q 'tickets:          none'; then
  pass "unknown baseline sha → warn, no tickets"
else
  fail "unknown baseline sha handling wrong"; echo "$out"
fi

rm -rf "$repo"

echo "---"
if [ "$fails" -eq 0 ]; then
  echo "all delta tests passed"
  exit 0
fi
echo "$fails test(s) failed"
exit 1
