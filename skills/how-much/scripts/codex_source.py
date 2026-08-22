"""Read a Codex rollout: session lookup, turns, and token_count events."""

import json
import os
import re
import sys
from collections import Counter
from pathlib import Path

from common import NoTurns, read_jsonl
from pricing import parse_rate_overrides
from report import select_turns
from usage import Usage


# response_item payload types that represent a tool invocation.
CODEX_CALL_SUFFIX = "_call"


# Synthetic user-role items Codex injects around a real prompt: XML-ish wrappers
# (<environment_context>, <user_instructions>, <skill>…) and the AGENTS.md
# preamble. None of them are typed prompts, so none start a turn.
CODEX_WRAPPER_RE = re.compile(r"^(<[a-z_][a-z0-9_]*>|# AGENTS\.md instructions for )")


# --- Codex rollouts --------------------------------------------------------

def codex_sessions_dir():
    return Path.home() / ".codex" / "sessions"


def rollout_meta(path):
    """session_meta payload of a rollout, or {} — it is the file's first line."""
    try:
        with open(path, encoding="utf-8") as fh:
            for line in fh:
                line = line.strip()
                if not line:
                    continue
                entry = json.loads(line)
                return entry.get("payload") or {} if entry.get("type") == "session_meta" else {}
    except (OSError, json.JSONDecodeError):
        return {}
    return {}


def codex_rollouts_by_recency():
    root = codex_sessions_dir()
    if not root.is_dir():
        return []
    return sorted(root.rglob("rollout-*.jsonl"),
                  key=lambda p: p.stat().st_mtime, reverse=True)


def newest_codex_rollout(cwd):
    """Most recently written Codex rollout whose session_meta names cwd, or None."""
    target = str(Path(cwd).resolve())
    for p in codex_rollouts_by_recency():
        if rollout_meta(p).get("cwd") == target:
            return p
    return None


def find_codex_rollout(args):
    """Newest Codex rollout for this cwd, or the one named by --session."""
    if args.transcript:
        return Path(args.transcript).expanduser()
    root = codex_sessions_dir()
    if not root.is_dir():
        sys.exit(f"no Codex session directory at {root}")
    if args.session:
        for p in codex_rollouts_by_recency():
            if args.session in p.name:
                return p
        sys.exit(f"no Codex rollout for session {args.session}")
    cwd = args.cwd or os.getcwd()
    newest = newest_codex_rollout(cwd)
    if newest is None:
        sys.exit(f"no Codex session recorded for {Path(cwd).resolve()}")
    return newest


def codex_item_text(payload):
    """Text of a response_item message payload."""
    content = payload.get("content")
    if isinstance(content, str):
        return content
    parts = [b.get("text", "") for b in content or []
             if isinstance(b, dict) and b.get("text")]
    return "\n".join(parts)


def codex_tool_name(payload):
    """Display name for a tool invocation item."""
    kind = payload.get("type", "")
    if kind == "function_call":
        name = payload.get("name") or "?"
        ns = payload.get("namespace")
        return f"{ns}.{name}" if ns else name
    return kind[:-len(CODEX_CALL_SUFFIX)] or kind


def is_codex_prompt_item(entry):
    """True for a response_item carrying a real user prompt (not a wrapper)."""
    payload = entry.get("payload") or {}
    if entry.get("type") != "response_item" or payload.get("type") != "message":
        return False
    if payload.get("role") != "user":
        return False
    text = codex_item_text(payload).strip()
    return bool(text) and not CODEX_WRAPPER_RE.match(text)


def codex_turns(entries, rates=None):
    """Split a rollout into turns of {prompt, system, usage, tools}.

    Interactive sessions emit an event_msg/user_message for every typed prompt;
    `codex exec` runs do not, so those fall back to the user-role response_item.
    Token counts arrive as their own event_msg/token_count records, and the
    model in force comes from the most recent turn_context.

    A token_count event does not always mean an API call happened: Codex also
    re-emits the current snapshot when a turn starts, repeating the previous
    last_token_usage verbatim. The cumulative total_token_usage is the tell —
    it only advances on a real call — so an event that does not move it is
    dropped, the way repeated message ids are deduplicated on the Claude side.
    """
    turns = []
    model = None
    running_total = None
    boundary_events = any(
        e.get("type") == "event_msg" and (e.get("payload") or {}).get("type") == "user_message"
        for e in entries)

    def start(prompt):
        turns.append({"prompt": " ".join((prompt or "").split()) or "(no text)",
                      "system": False, "usage": Usage(), "tools": Counter()})

    def current():
        if not turns:
            start("(session start)")
        return turns[-1]

    for entry in entries:
        kind, payload = entry.get("type"), entry.get("payload") or {}
        if kind == "turn_context":
            model = payload.get("model") or model
        elif kind == "event_msg":
            event = payload.get("type")
            if event == "user_message" and boundary_events:
                start(payload.get("message"))
            elif event == "token_count":
                info = payload.get("info") or {}
                last = info.get("last_token_usage")
                cumulative = (info.get("total_token_usage") or {}).get("total_tokens")
                if not last:
                    continue
                if (cumulative is not None and running_total is not None
                        and cumulative <= running_total):
                    continue        # snapshot re-emitted, no new API call
                if cumulative is not None:
                    running_total = cumulative
                current()["usage"].add_codex_call(model, last, rates)
        elif kind == "response_item":
            if not boundary_events and is_codex_prompt_item(entry):
                start(codex_item_text(payload))
            elif (payload.get("type", "").endswith(CODEX_CALL_SUFFIX)
                    and payload.get("type") != "function_call_output"):
                current()["tools"][codex_tool_name(payload)] += 1
    return turns


def build_codex_report(args):
    rates = parse_rate_overrides(args.rates)
    rollout = find_codex_rollout(args)
    entries = read_jsonl(rollout)
    if not entries:
        sys.exit(f"rollout is empty: {rollout}")

    # A turn with no API call is an injected item or an aborted prompt, not spend.
    turns = [t for t in codex_turns(entries, rates) if t["usage"].calls]
    if not turns:
        raise NoTurns("codex", rollout)
    selected = select_turns(turns, args.n)

    total = Usage()
    out_turns = []
    for offset, turn in enumerate(selected):
        usage = turn["usage"]
        total.merge(usage)
        out_turns.append({
            "index": -(len(selected) - offset),
            "prompt": turn["prompt"],
            "system": turn["system"],
            "tools": dict(turn["tools"]),
            "subagents": [],
            "usage": usage.to_dict(),
            "subagent_usage": Usage().to_dict(),
            "turn_total_cost_usd": round(usage.cost, 6),
        })

    session = rollout_meta(rollout).get("id") or rollout.stem
    return {"session": session, "transcript": str(rollout), "source": "codex",
            "turns": out_turns, "total": total.to_dict()}
