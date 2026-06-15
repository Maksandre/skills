#!/usr/bin/env bash
# Initializes the .qa/ directory structure for qa-onboarding skill
# Usage: ./scripts/init.sh [project_root]
#   project_root - path to the project (default: current directory)

set -euo pipefail

PROJECT_ROOT="${1:-.}"

QA_DIR="${PROJECT_ROOT}/.qa"

if [ -d "$QA_DIR" ]; then
  echo ".qa/ directory already exists at ${QA_DIR} — skipping initialization."
  echo "Delete it first if you want a fresh start."
  exit 0
fi

# Detect main branch and current HEAD (onboarding baseline for delta re-runs)
MAIN_BRANCH="main"
GIT_HEAD="null"
if git -C "$PROJECT_ROOT" rev-parse --git-dir &>/dev/null; then
  if git -C "$PROJECT_ROOT" show-ref --verify --quiet refs/heads/master 2>/dev/null; then
    MAIN_BRANCH="master"
  fi
  GIT_HEAD="$(git -C "$PROJECT_ROOT" rev-parse HEAD 2>/dev/null || echo null)"
fi

echo "Initializing .qa/ directory structure..."

# Create directory tree
mkdir -p "$QA_DIR/knowledge/product"
mkdir -p "$QA_DIR/knowledge/architecture"
mkdir -p "$QA_DIR/knowledge/dependencies"
mkdir -p "$QA_DIR/knowledge/testing"
mkdir -p "$QA_DIR/knowledge/toolchain"
mkdir -p "$QA_DIR/issues"
mkdir -p "$QA_DIR/tickets"

# Create config.json
# last_onboarded_head is the delta baseline: re-onboarding diffs this..HEAD to
# find what changed. Updated by scripts/delta.sh --record at the end of every
# successful onboarding run.
if [ "$GIT_HEAD" = "null" ]; then
  HEAD_JSON="null"
else
  HEAD_JSON="\"${GIT_HEAD}\""
fi
cat > "$QA_DIR/config.json" << EOF
{
  "branch": "${MAIN_BRANCH}",
  "last_onboarded_head": ${HEAD_JSON}
}
EOF

# Create knowledge index files
echo "# Product"      > "$QA_DIR/knowledge/product/index.md"
echo "# Architecture" > "$QA_DIR/knowledge/architecture/index.md"
echo "# Dependencies" > "$QA_DIR/knowledge/dependencies/index.md"
echo "# Testing"      > "$QA_DIR/knowledge/testing/index.md"
echo "# Toolchain"    > "$QA_DIR/knowledge/toolchain/index.md"

# Create test credo
cat > "$QA_DIR/credo.md" << 'EOF'
# Test Credo

These rules apply to every test designed, written, and reviewed in this project. All QA agents must read and follow this file.

## No mocks
- Never use mocking libraries, stubs, fakes, spies, or test doubles
- If a fake object stands in for a real dependency, that is mocking
- Every test exercises real code paths with real implementations
- If a component can only be tested with mocks (e.g., external paid API with no sandbox), skip it and document why

## Test user-facing behavior, not implementation details
- Verify what a user or caller would observe: inputs, outputs, side effects, state changes
- Never assert on: internal method call counts, private variable values, execution order, debug log messages
- Litmus test: "If I refactored internals without changing behavior, would this test break?" If yes, it's wrong.

## Tests must be meaningful
- Every test verifies actual logic, not trivially passes
- No asserting a constructor returns non-null
- Tests must match the scenario described in the test plan item

## No dead code tests
- Every test maps to a real, reachable code path
- Skip: unused functions, unreachable branches, commented-out blocks
- Skip: trivial getters/setters, pure boilerplate with no logic
- Skip: third-party library behavior — test YOUR code's use of the library

## Follow project conventions
- File location, naming, imports, structure, and assertion style must match existing tests
EOF

# Create initial tech-writer tickets
cat > "$QA_DIR/tickets/init-product.md" << 'EOF'
# Product Research

## Target
`.qa/knowledge/product/index.md`

## Instructions

Complete every step below. Do not skip any. Each step is mandatory.

- [ ] **Read local project files** — README, CONTRIBUTING, CHANGELOG, package.json / Cargo.toml / pyproject.toml / go.mod, docs/ folder, any .md files in the root
- [ ] **Extract project metadata** — from manifests find: project name, description, homepage URL, repository URL, keywords, links to documentation
- [ ] **Search the web using WebSearch tool** — you MUST call WebSearch at least 3 times to look up:
  - Official documentation and website for this project
  - GitHub repository — issues, discussions, common user problems
  - Blog posts, tutorials, or guides about this project
  - Forum discussions (Stack Overflow, Reddit, Discord archives) mentioning this project
  - If the project is small/private and has no web presence, note that and move on
- [ ] **Research external integrations** — read source code (imports, config files, API calls) to identify third-party APIs, services, databases, or protocols. Use WebSearch to find their documentation, edge cases, and common failure modes
- [ ] **Write findings** to the target file with these sections:
  - Product name, description, domain, target audience
  - Key user flows
  - External integrations (name, purpose, API endpoints, auth, failure modes)
  - Critical paths that must be tested thoroughly
  - Domain-specific testing considerations
  - External documentation links
EOF

cat > "$QA_DIR/tickets/init-architecture.md" << 'EOF'
# Architecture Research

## Target
`.qa/knowledge/architecture/index.md`

## Instructions

Complete every step below. Do not skip any. Each step is mandatory.

- [ ] **Map the directory structure** — read root directory and src/, identify top-level modules/packages/crates
- [ ] **Identify entry points** — find main(), index.ts, app.py, lib.rs, or equivalent. Trace the startup flow
- [ ] **Map component boundaries** — what are the major subsystems? How do they communicate? (function calls, events, HTTP, message queues)
- [ ] **Trace data flows** — for each major feature, trace how data enters the system, gets processed, and exits
- [ ] **Read config files** — .env.example, docker-compose, CI configs, infra configs. Document what they configure
- [ ] **Identify critical paths** — which code paths handle money, auth, permissions, or data integrity?
- [ ] **Record any project-level scope/audit signals** — if the project ships scope manifests, audit configs, prior-audit reports, or known-issue lists, summarise what they say as **informational context only** ("the project README states X" / "prior auditor Y reported Z"). Do not phrase any of it as a rule for downstream agents — the authoritative review scope is the `{{SCOPE}}` the user passes to `qa-find-bugs`.
- [ ] **Write findings** to the target file with these sections:
  - Directory structure overview
  - Entry points and startup flow
  - Component/module map with responsibilities
  - Data flow diagrams (text-based)
  - Critical paths
  - Configuration and environment
  - Project-level scope signals (informational; not a filter) — include only if such signals exist
EOF

cat > "$QA_DIR/tickets/init-dependencies.md" << 'EOF'
# Dependencies Research

## Target
`.qa/knowledge/dependencies/index.md`

## Instructions

Complete every step below. Do not skip any. Each step is mandatory.

- [ ] **Read all package manifests** — package.json, Cargo.toml, go.mod, requirements.txt, pyproject.toml, pom.xml, or equivalent
- [ ] **Categorize dependencies** — split into: core runtime, testing, build tooling, dev utilities, optional/peer
- [ ] **Identify critical dependencies** — which ones handle: crypto, auth, networking, database, serialization, consensus? These are high-risk for bugs
- [ ] **Check for version constraints** — pinned versions, ranges, workspace dependencies, overrides, patches
- [ ] **Identify external services** — databases, message queues, APIs, cloud services referenced in code or config
- [ ] **Write findings** to the target file with these sections:
  - Package manager and lockfile info
  - Critical runtime dependencies (name, purpose, version, why it matters)
  - External services and infrastructure
  - Dev/build dependencies summary
  - Version pinning strategy
EOF

cat > "$QA_DIR/tickets/init-testing.md" << 'EOF'
# Test Patterns Analysis

## Target
`.qa/knowledge/testing/index.md`

## Instructions

Complete every step below. Do not skip any. Each step is mandatory.

- [ ] **Find all test files** — search for *.test.*, *.spec.*, _test.*, test_*, /tests/, /__tests__/, and any test directories
- [ ] **Count tests** — total test files, total test cases (approximate), tests per module/package
- [ ] **Read 3-5 representative test files** — pick tests from different modules to understand patterns
- [ ] **Document the test framework** — which framework (jest, pytest, cargo test, go test, etc.), assertion style, runner config
- [ ] **Document test patterns** — setup/teardown, fixtures, mocking strategies, test data management
- [ ] **Document test organization** — file naming conventions, describe/it blocks, test grouping, test categories (unit/integration/e2e)
- [ ] **Identify coverage gaps** — which modules have no tests? Which critical paths are untested?
- [ ] **Check CI test commands** — read CI config to find how tests are run in CI, any special flags or environments
- [ ] **Write findings** to the target file with these sections:
  - Test framework and configuration
  - Test counts and distribution
  - Naming conventions and organization
  - Common patterns (setup, mocking, assertions)
  - Coverage gaps
  - CI test configuration
EOF

echo ""
echo "Done! Created .qa/ structure:"
echo ""
echo "  .qa/"
echo "  ├── config.json              (branch: ${MAIN_BRANCH})"
echo "  ├── credo.md                 (test quality rules)"
echo "  ├── knowledge/"
echo "  │   ├── product/index.md"
echo "  │   ├── architecture/index.md"
echo "  │   ├── dependencies/index.md"
echo "  │   ├── testing/index.md"
echo "  │   └── toolchain/index.md"
echo "  ├── issues/"
echo "  └── tickets/"
echo "      ├── init-product.md"
echo "      ├── init-architecture.md"
echo "      ├── init-dependencies.md"
echo "      └── init-testing.md"
echo ""
echo "Next: run qa-onboarding to populate the knowledge base."
