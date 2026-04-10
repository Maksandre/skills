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

# Detect main branch
MAIN_BRANCH="main"
if git -C "$PROJECT_ROOT" rev-parse --git-dir &>/dev/null; then
  if git -C "$PROJECT_ROOT" show-ref --verify --quiet refs/heads/master 2>/dev/null; then
    MAIN_BRANCH="master"
  fi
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
cat > "$QA_DIR/config.json" << EOF
{
  "branch": "${MAIN_BRANCH}"
}
EOF

# Create knowledge index files
echo "# Product"      > "$QA_DIR/knowledge/product/index.md"
echo "# Architecture" > "$QA_DIR/knowledge/architecture/index.md"
echo "# Dependencies" > "$QA_DIR/knowledge/dependencies/index.md"
echo "# Testing"      > "$QA_DIR/knowledge/testing/index.md"
echo "# Toolchain"    > "$QA_DIR/knowledge/toolchain/index.md"

# Create initial tech-writer tickets
cat > "$QA_DIR/tickets/init-product.md" << 'EOF'
# Product Research

## Type
research

## Target
product

## Instructions
You are in the root of a software project. Your job is to deeply understand what this product does, who it's for, and how it works — so that a QA agent can write meaningful tests.

Do the following:

1. **Read local project files** — README, CONTRIBUTING, CHANGELOG, package.json / Cargo.toml / pyproject.toml / go.mod, docs/ folder, any .md files in the root.

2. **Extract project metadata** — From manifests, find the project name, description, homepage URL, repository URL, keywords, and links to documentation.

3. **Search the web** — Using WebSearch, look up:
   - Official documentation and website for this project
   - GitHub repository — issues, discussions, common user problems
   - Blog posts, tutorials, or guides about this project
   - Forum discussions (Stack Overflow, Reddit, Discord archives) mentioning this project
   - If the project is small/private and has no web presence, note that and move on

4. **Research external integrations** — Read the source code (imports, config files, API calls) to identify third-party APIs, services, databases, or protocols. Search the web for their documentation to understand the integration points, edge cases, and common failure modes.

5. **Synthesize findings** into:
   - Product name, description, domain, target audience
   - Key user flows
   - External integrations (name, purpose, API endpoints, auth, failure modes)
   - Critical paths that must be tested thoroughly
   - Domain-specific testing considerations
   - External documentation links
EOF

cat > "$QA_DIR/tickets/init-architecture.md" << 'EOF'
# Research Architecture

## Type
tech-writer

## Status
open

## Description
Research the architecture: system structure, components, data flows, entry points, critical paths

## Context
Start with src/ directory structure, entry points, config files, and any architecture docs
EOF

cat > "$QA_DIR/tickets/init-dependencies.md" << 'EOF'
# Research Dependencies

## Type
tech-writer

## Status
open

## Description
Research dependencies: external packages, services, APIs, why they matter

## Context
Start with package manifests (package.json, requirements.txt, go.mod, Cargo.toml, etc.)
EOF

cat > "$QA_DIR/tickets/init-testing.md" << 'EOF'
# Test Patterns Analysis

## Type
research

## Target
test-patterns

## Instructions
Analyze the existing test patterns in this codebase. Describe:

1. Test framework and assertion style used
2. File naming conventions for tests
3. Common test setup/teardown patterns
4. Mocking strategies
5. Test organization (describe/it blocks, test groups)

Find test files (*.test.*, *.spec.*, _test.*, test_*, /tests/, /__tests__/) and read representative samples.

Be concise.
EOF

echo ""
echo "Done! Created .qa/ structure:"
echo ""
echo "  .qa/"
echo "  ├── config.json              (branch: ${MAIN_BRANCH})"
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
