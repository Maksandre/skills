"""Turn selection and the text report."""

import sys


def select_turns(turns, n):
    """The last N turns, or all of them for 'all'."""
    if str(n).lower() in ("all", "*"):
        selected = turns
    else:
        try:
            count = max(1, int(n))
        except ValueError:
            sys.exit(f"not a turn count: {n}")
        selected = turns[-count:]
    if not selected:
        sys.exit("no completed turns to report yet")
    return selected


# --- Rendering -------------------------------------------------------------

def fmt_tokens(n):
    if n >= 1_000_000:
        return f"{n / 1_000_000:.2f}M"
    if n >= 1_000:
        return f"{n / 1_000:.1f}K"
    return str(n)


def fmt_cost(c):
    if c == 0:
        return "$0"
    if c < 0.01:
        return f"${c:.4f}"
    return f"${c:.2f}"


def render_table(rows, headers, aligns):
    widths = [len(h) for h in headers]
    for row in rows:
        if row is None:
            continue
        for i, cell in enumerate(row):
            widths[i] = max(widths[i], len(str(cell)))

    def line(cells, pad=" "):
        parts = []
        for i, cell in enumerate(cells):
            s = str(cell)
            parts.append(s.rjust(widths[i], pad) if aligns[i] == "r"
                         else s.ljust(widths[i], pad))
        return "  ".join(parts).rstrip()

    out = [line(headers), line(["-" * w for w in widths], "-")]
    for row in rows:
        out.append(line(row) if row is not None else line(["-" * w for w in widths], "-"))
    return "\n".join(out)


def render(report):
    lines = []
    lines.append(f"Session {report['session']}  ·  last {len(report['turns'])} turn(s)")
    lines.append("")

    headers = ["#", "Turn", "Calls", "Input", "CacheW", "CacheR", "Output", "Cost"]
    aligns = ["r", "l", "r", "r", "r", "r", "r", "r"]
    rows = []
    for t in report["turns"]:
        u = t["usage"]
        label = ("↺ " if t.get("system") else "") + t["prompt"]
        label = label[:44] + ("…" if len(label) > 44 else "")
        rows.append([t["index"], label, u["api_calls"], fmt_tokens(u["input"]),
                     fmt_tokens(u["cache_write_5m"] + u["cache_write_1h"]),
                     fmt_tokens(u["cache_read"]), fmt_tokens(u["output"]),
                     fmt_cost(u["cost_usd"])])
        for sub in t["subagents"]:
            su = sub["usage"]
            name = f"  └ {sub['agent_type']} ({sub['id'][:8]})"
            rows.append(["", name[:46], su["api_calls"], fmt_tokens(su["input"]),
                         fmt_tokens(su["cache_write_5m"] + su["cache_write_1h"]),
                         fmt_tokens(su["cache_read"]), fmt_tokens(su["output"]),
                         fmt_cost(su["cost_usd"])])
    tot = report["total"]
    rows.append(None)
    rows.append(["", "TOTAL", tot["api_calls"], fmt_tokens(tot["input"]),
                 fmt_tokens(tot["cache_write_5m"] + tot["cache_write_1h"]),
                 fmt_tokens(tot["cache_read"]), fmt_tokens(tot["output"]),
                 fmt_cost(tot["cost_usd"])])
    lines.append(render_table(rows, headers, aligns))
    lines.append("")

    for t in report["turns"]:
        if not t["tools"] and not t["subagents"]:
            continue
        tools = ", ".join(f"{k} ×{v}" for k, v in sorted(t["tools"].items(),
                                                         key=lambda kv: -kv[1]))
        lines.append(f"[{t['index']}] tools: {tools or '(none)'}")
        for sub in t["subagents"]:
            stools = ", ".join(f"{k} ×{v}" for k, v in sorted(sub["tools"].items(),
                                                              key=lambda kv: -kv[1]))
            lines.append(f"     └ {sub['agent_type']} ({sub['model'] or '?'}): "
                         f"{stools or 'no tools'}")
    lines.append("")

    if any(t.get("system") for t in report["turns"]):
        lines.append("↺ = harness-injected turn (background task notification), "
                     "not a typed prompt")
    models = ", ".join(f"{m} ×{n}" for m, n in tot["models"].items())
    lines.append(f"models: {models}")
    if tot.get("server_tools"):
        st = ", ".join(f"{k.replace('_requests', '')} ×{v}"
                       for k, v in tot["server_tools"].items())
        lines.append(f"server tools: {st}")
    lines.append(f"thinking tokens: {fmt_tokens(tot['thinking'])} (billed as output)")
    lines.append(f"total tokens: {fmt_tokens(tot['total_tokens'])}  ·  "
                 f"total cost: {fmt_cost(tot['cost_usd'])}")
    if report.get("source") == "codex":
        lines.append("source: Codex rollout · cached input is part of input and "
                     "billed at 0.1× · spawned agents are not attributed")
    if tot.get("unpriced_models"):
        hint = (" (add one with --rates SLUG=IN/OUT)"
                if report.get("source") == "codex" else "")
        lines.append(f"NOTE: no price on file for {', '.join(tot['unpriced_models'])}; "
                     f"those tokens are counted but not costed{hint}.")
    return "\n".join(lines)
