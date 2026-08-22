"""Read a Claude Code session: transcript tree, turns, and subagents."""

import json
import os
import re
import sys
from collections import Counter, OrderedDict
from pathlib import Path

from common import NoTurns, read_jsonl
from report import select_turns
from usage import Usage


AGENT_TOOL_NAMES = {"Agent", "Task"}


# --- Transcript loading ----------------------------------------------------

def encode_cwd(path):
    return re.sub(r"[^a-zA-Z0-9]", "-", str(path))


def claude_project_dir(cwd):
    return Path.home() / ".claude" / "projects" / encode_cwd(Path(cwd).resolve())


def newest_claude_transcript(cwd):
    """Most recently written Claude transcript for cwd, or None."""
    proj = claude_project_dir(cwd)
    if not proj.is_dir():
        return None
    files = sorted(proj.glob("*.jsonl"), key=lambda p: p.stat().st_mtime)
    return files[-1] if files else None


def find_transcript(args):
    if args.transcript:
        return Path(args.transcript).expanduser()
    cwd = args.cwd or os.getcwd()
    proj = claude_project_dir(cwd)
    if not proj.is_dir():
        sys.exit(f"no transcript directory for {cwd} ({proj})")
    if args.session:
        p = proj / f"{args.session}.jsonl"
        if not p.exists():
            sys.exit(f"session transcript not found: {p}")
        return p
    newest = newest_claude_transcript(cwd)
    if newest is None:
        sys.exit(f"no session transcripts in {proj}")
    return newest


def active_branch(entries):
    """Return entries on the live conversation path.

    The transcript is a tree: rewinds and re-submitted prompts leave abandoned
    siblings behind. The live conversation is the path from the newest main-chain
    entry back to the root via parentUuid.
    """
    by_uuid = {e["uuid"]: e for e in entries if e.get("uuid")}
    leaf = None
    for e in reversed(entries):
        if e.get("uuid") and not e.get("isSidechain") and e.get("type") in ("user", "assistant"):
            leaf = e
            break
    if leaf is None:
        return []
    chain, seen = [], set()
    node = leaf
    while node is not None and node["uuid"] not in seen:
        seen.add(node["uuid"])
        chain.append(node)
        parent = node.get("parentUuid")
        node = by_uuid.get(parent) if parent else None
    chain.reverse()
    return chain


def is_prompt(entry):
    """True for a real typed/pasted user prompt (not a tool result or meta note)."""
    if entry.get("type") != "user" or entry.get("isSidechain"):
        return False
    if entry.get("isMeta") or entry.get("sourceToolUseID"):
        return False
    content = entry.get("message", {}).get("content")
    if isinstance(content, list):
        if not any(b.get("type") == "text" for b in content):
            return False
    return bool(entry.get("promptSource")) or isinstance(content, str)


def prompt_text(entry):
    content = entry.get("message", {}).get("content")
    if isinstance(content, str):
        text = content
    else:
        text = " ".join(b.get("text", "") for b in content or []
                        if b.get("type") == "text")
    cmd = re.search(r"<command-name>(.*?)</command-name>", text, flags=re.S)
    if cmd:
        args = re.search(r"<command-args>(.*?)</command-args>", text, flags=re.S)
        return " ".join(f"{cmd.group(1)} {args.group(1) if args else ''}".split())
    notif = re.search(r"<task-notification>(.*?)(?:</task-notification>|\Z)",
                      text, flags=re.S)
    if notif:
        body = notif.group(1)
        summary = re.search(r"<summary>(.*?)</summary>", body, flags=re.S)
        if summary:
            return " ".join(summary.group(1).split())
        status = re.search(r"<status>(.*?)</status>", body, flags=re.S)
        if status:
            return f"background task {' '.join(status.group(1).split())}"
        return "background task notification"
    text = re.sub(r"<system-reminder>.*?</system-reminder>", " ", text, flags=re.S)
    text = re.sub(r"</?[a-z-]+>", " ", text)
    return " ".join(text.split()) or "(no text)"


def is_system_injected(entry):
    """True for a turn the harness started on its own (e.g. a task notification)."""
    return entry.get("promptSource") == "system"


def split_turns(chain):
    """Group the branch into turns, each starting at a user prompt."""
    turns = []
    for entry in chain:
        if is_prompt(entry) or not turns:
            started = is_prompt(entry)
            turns.append({"prompt": prompt_text(entry) if started else "(session start)",
                          "system": started and is_system_injected(entry),
                          "entries": []})
        turns[-1]["entries"].append(entry)
    return turns


# --- Subagents -------------------------------------------------------------

def load_subagents(transcript):
    """Map agentId -> {meta, entries} for every subagent of this session."""
    sub_dir = transcript.with_suffix("") / "subagents"
    agents = {}
    if not sub_dir.is_dir():
        return agents
    for meta_path in sorted(sub_dir.glob("agent-*.meta.json")):
        agent_id = meta_path.name[len("agent-"):-len(".meta.json")]
        jsonl = sub_dir / f"agent-{agent_id}.jsonl"
        try:
            meta = json.loads(meta_path.read_text())
        except (OSError, json.JSONDecodeError):
            meta = {}
        agents[agent_id] = {
            "id": agent_id,
            "meta": meta,
            "entries": read_jsonl(jsonl) if jsonl.exists() else [],
        }
    return agents


def descendants(agent_id, agents):
    """agent_id plus every agent it spawned, recursively."""
    out = [agent_id]
    for aid, a in agents.items():
        if a["meta"].get("parentAgentId") == agent_id:
            out.extend(descendants(aid, agents))
    return out


def tally(entries, seen_ids):
    """Sum usage over assistant entries, de-duplicating repeated message ids.

    One API response is written as several JSONL lines (one per content block),
    each carrying an identical copy of `usage`. Keying on message.id counts each
    response exactly once.
    """
    usage = Usage()
    for e in entries:
        if e.get("type") != "assistant":
            continue
        msg = e.get("message") or {}
        u = msg.get("usage")
        if not u:
            continue
        key = msg.get("id") or e.get("requestId") or e.get("uuid")
        if key in seen_ids:
            continue
        seen_ids.add(key)
        usage.add_message(msg.get("model"), u, e.get("timestamp"))
    return usage


def tool_counts(entries):
    counts = Counter()
    for e in entries:
        if e.get("type") != "assistant":
            continue
        for block in e.get("message", {}).get("content", []) or []:
            if block.get("type") == "tool_use":
                counts[block.get("name", "?")] += 1
    return counts


def turn_agent_ids(entries, agents):
    """agentIds spawned during this turn, including nested ones."""
    tool_use_ids, direct = set(), []
    for e in entries:
        if e.get("type") == "assistant":
            for block in e.get("message", {}).get("content", []) or []:
                if block.get("type") == "tool_use" and block.get("name") in AGENT_TOOL_NAMES:
                    tool_use_ids.add(block.get("id"))
        result = e.get("toolUseResult")
        if isinstance(result, dict) and result.get("agentId"):
            direct.append(result["agentId"])
    for aid, a in agents.items():
        if a["meta"].get("toolUseId") in tool_use_ids:
            direct.append(aid)
    ordered = OrderedDict()
    for aid in direct:
        for d in descendants(aid, agents):
            ordered.setdefault(d, None)
    return [a for a in ordered if a in agents]


def build_claude_report(args):
    transcript = find_transcript(args)
    entries = read_jsonl(transcript)
    if not entries:
        sys.exit(f"transcript is empty: {transcript}")

    chain = entries if args.include_forks else active_branch(entries)
    chain = [e for e in chain if not e.get("isSidechain")]
    turns = split_turns(chain)

    # The turn that invoked this report has no completed assistant usage yet.
    while turns and not any(e.get("type") == "assistant" and
                            (e.get("message") or {}).get("usage") for e in turns[-1]["entries"]):
        turns.pop()
    if not turns:
        raise NoTurns("claude", transcript)

    selected = select_turns(turns, args.n)

    agents = load_subagents(transcript)
    seen_ids = set()
    total = Usage()
    out_turns = []
    for offset, turn in enumerate(selected):
        index = -(len(selected) - offset)
        usage = tally(turn["entries"], seen_ids)
        sub_usage = Usage()
        subs = []
        for aid in turn_agent_ids(turn["entries"], agents):
            agent = agents[aid]
            su = tally(agent["entries"], seen_ids)
            if not su.calls:
                continue
            model = next(iter(su.models), None)
            subs.append({"id": aid,
                         "agent_type": agent["meta"].get("agentType", "agent"),
                         "model": model,
                         "tools": dict(tool_counts(agent["entries"])),
                         "usage": su.to_dict()})
            sub_usage.merge(su)
        total.merge(usage).merge(sub_usage)
        out_turns.append({
            "index": index,
            "prompt": turn["prompt"] or "(no text)",
            "system": turn.get("system", False),
            "tools": dict(tool_counts(turn["entries"])),
            "subagents": subs,
            "usage": usage.to_dict(),
            "subagent_usage": sub_usage.to_dict(),
            "turn_total_cost_usd": round(usage.cost + sub_usage.cost, 6),
        })

    return {"session": transcript.stem, "transcript": str(transcript),
            "source": "claude", "turns": out_turns, "total": total.to_dict()}
