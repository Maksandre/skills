#!/usr/bin/env bash
# test-snapshot.sh — unit test for snapshot.sh
set -u

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$TESTS_DIR/../../.." && pwd)"
SKILL_DIR="$REPO_ROOT/plugins/qa/skills/migrate-annotations"
SNAPSHOT="$SKILL_DIR/scripts/snapshot.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Set up: two files in scope, one with an annotation, one without
mkdir -p "$tmp/src"
cat > "$tmp/src/with_anno.py" <<'EOF'
# @qa-review: reviewed — auth flow — checked input validation
def login(u, p): return True
EOF
cat > "$tmp/src/no_anno.py" <<'EOF'
def hello(): return "hi"
EOF
cd "$tmp" && git init -q -b main && git config user.email t@t && git config user.name T \
  && git add . && git commit -q -m init

# Run snapshot
"$SNAPSHOT" src/

# Assert manifest exists
if [ ! -f .qa/annotations-snapshot/manifest.json ]; then
  echo "FAIL: manifest.json not written"
  exit 1
fi

# Assert with_anno.py was snapshotted
if [ ! -f .qa/annotations-snapshot/src/with_anno.py ]; then
  echo "FAIL: src/with_anno.py not snapshotted"
  exit 1
fi

# Assert no_anno.py was NOT snapshotted
if [ -f .qa/annotations-snapshot/src/no_anno.py ]; then
  echo "FAIL: src/no_anno.py was snapshotted but has no annotation"
  exit 1
fi

# Assert manifest lists the file
if ! grep -q '"src/with_anno.py"' .qa/annotations-snapshot/manifest.json; then
  echo "FAIL: manifest does not list src/with_anno.py"
  cat .qa/annotations-snapshot/manifest.json
  exit 1
fi

# Assert manifest has a git_head field with the actual SHA
expected_head="$(git rev-parse HEAD)"
if ! grep -q "\"git_head\":[[:space:]]*\"$expected_head\"" .qa/annotations-snapshot/manifest.json; then
  echo "FAIL: manifest git_head wrong (expected $expected_head)"
  cat .qa/annotations-snapshot/manifest.json
  exit 1
fi

echo "PASS: snapshot.sh"
