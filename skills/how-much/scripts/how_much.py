#!/usr/bin/env python3
"""Compute token usage and cost for the last N turns of an agent session.

Two sources are supported:

  claude  the JSONL transcript Claude Code writes under
          ~/.claude/projects/<encoded-cwd>/<session-id>.jsonl, plus the
          per-subagent transcripts under <session-id>/subagents/agent-*.jsonl
  codex   the rollout Codex writes under
          ~/.codex/sessions/YYYY/MM/DD/rollout-<ts>-<session-id>.jsonl

Usage:
    how_much.py [N] [--json] [--session ID] [--transcript PATH]
                [--cwd DIR] [--include-forks] [--source auto|claude|codex]
                [--rates SLUG=IN/OUT,...]
"""

import argparse
import json
import os
import sys
from pathlib import Path

from claude_source import build_claude_report, newest_claude_transcript
from codex_source import build_codex_report, newest_codex_rollout
from common import NoTurns
from report import render


# --- Main ------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("n", nargs="?", default="1",
                    help="how many recent turns to report (default 1, 'all' for everything)")
    ap.add_argument("--json", action="store_true", help="emit JSON instead of a table")
    ap.add_argument("--session", help="session id (default: most recent for this cwd)")
    ap.add_argument("--transcript", help="explicit path to a session .jsonl")
    ap.add_argument("--cwd", help="project directory (default: current)")
    ap.add_argument("--include-forks", action="store_true",
                    help="Claude only: also count abandoned branches "
                         "(rewinds, re-submitted prompts)")
    ap.add_argument("--source", choices=("auto", "claude", "codex"), default="auto",
                    help="which agent wrote the session (default: auto-detect from cwd)")
    ap.add_argument("--rates", metavar="SLUG=IN/OUT,...",
                    help="Codex only: USD per 1M tokens for model slugs with no "
                         "price on file, e.g. gpt-5.5=1.25/10")
    args = ap.parse_args()

    build = build_codex_report if resolve_source(args) == "codex" else build_claude_report
    try:
        report = build(args)
    except NoTurns as empty:
        sys.exit(explain_empty(empty, args))
    print(json.dumps(report, indent=2) if args.json else render(report))


def resolve_source(args):
    """Which agent wrote the session being measured.

    On 'auto', whichever of the two wrote a session for this cwd most
    recently — that is the session the caller just came out of.
    """
    if args.source != "auto":
        return args.source
    if args.transcript:
        return sniff_source(Path(args.transcript).expanduser())
    cwd = args.cwd or os.getcwd()
    claude, codex = newest_claude_transcript(cwd), newest_codex_rollout(cwd)
    if codex is None:
        return "claude"
    if claude is None:
        return "codex"
    return "codex" if codex.stat().st_mtime > claude.stat().st_mtime else "claude"


def sniff_source(path):
    """Tell the two transcript formats apart by their first record."""
    try:
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                if not line.strip():
                    continue
                entry = json.loads(line)
                return "codex" if entry.get("type") == "session_meta" or "payload" in entry \
                    else "claude"
    except (OSError, json.JSONDecodeError):
        pass
    return "claude"


def explain_empty(empty, args):
    """Message for an empty report, pointing at the other source if it has one."""
    msg = str(empty)
    if args.transcript or args.session:
        return msg
    cwd = args.cwd or os.getcwd()
    name, found = ("codex", newest_codex_rollout(cwd)) if empty.source == "claude" \
        else ("claude", newest_claude_transcript(cwd))
    if found is not None:
        msg += f"; a {name} session for this directory exists — try --source {name}"
    return msg


if __name__ == "__main__":
    main()
