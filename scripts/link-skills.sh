#!/usr/bin/env bash
set -euo pipefail

# Dev-only: link every skill in skills/ into the harness directories that read
# them, so an edit in this repo is live immediately and `git pull` is the whole
# update story.
#
#   ./scripts/link-skills.sh            # this repo's .claude/skills (project scope)
#   ./scripts/link-skills.sh --global   # also ~/.claude/skills and ~/.agents/skills
#
# Consumers do not need this script; they install with `npx skills add <owner>/<repo>`.

REPO="$(cd "$(dirname "$0")/.." && pwd)"
DESTS=("$REPO/.claude/skills")

if [ "${1:-}" = "--global" ]; then
  DESTS+=("$HOME/.claude/skills" "$HOME/.agents/skills")
elif [ $# -gt 0 ]; then
  echo "usage: $(basename "$0") [--global]" >&2
  exit 2
fi

skills=()
while IFS= read -r skill_md; do
  skills+=("$(dirname "$skill_md")")
done < <(find "$REPO/skills" -maxdepth 3 -name SKILL.md | sort)

if [ ${#skills[@]} -eq 0 ]; then
  echo "no skills found under $REPO/skills" >&2
  exit 1
fi

for dest in "${DESTS[@]}"; do
  mkdir -p "$dest"
  for src in "${skills[@]}"; do
    name="$(basename "$src")"
    target="$dest/$name"

    # Only ever replace a symlink. A real directory is someone's own copy;
    # report it and move on rather than deleting their files.
    if [ -e "$target" ] && [ ! -L "$target" ]; then
      echo "skip $name: $target exists and is not a symlink" >&2
      continue
    fi

    # Inside the repo, link relatively so the tree survives a clone or a move.
    link="$src"
    case "$dest" in
      "$REPO"/*) link="$(python3 -c 'import os,sys; print(os.path.relpath(*sys.argv[1:3]))' "$src" "$dest")" ;;
    esac

    ln -sfn "$link" "$target"
    echo "linked $name -> $link"
  done
done
