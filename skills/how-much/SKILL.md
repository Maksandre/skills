---
name: how-much
description: Report the token usage and dollar cost of recent turns in this Claude Code session — or in a Codex session for the same directory — broken down by turn, model, tool, and subagent. Use when the user asks "how much did that cost", "how many tokens did you use", "/how-much N", or wants a spend breakdown of the last N messages.
allowed-tools: Bash
---

# how-much

## Run

```bash
python3 <skill-base-dir>/scripts/how_much.py <N>
```

Run it from the project directory of the session you measure. `<skill-base-dir>` is this skill's base directory, given to you when the skill loads.

`<N>` is the number of recent turns:

- `/how-much 2` → `2`
- no number → `1`
- `all` → the whole session

| Flag | Effect |
|---|---|
| `--json` | JSON output instead of the table |
| `--session ID` | measure this session id (default: newest for this cwd) |
| `--transcript PATH` | measure this `.jsonl` transcript or Codex rollout |
| `--cwd DIR` | project directory used to find the session |
| `--include-forks` | Claude only: also count abandoned branches (rewinds, re-sent prompts) |
| `--source` | `auto` (default), `claude`, or `codex` |
| `--rates` | Codex only: `SLUG=IN/OUT,...` USD per 1M tokens for unpriced models |

## Rules

- One turn = one user prompt plus every API call, tool call, and subagent that ran before the next user prompt.
- The turn that ran `/how-much` is not counted, so `-1` is the turn before it.
- Turns started by the harness (a background agent waking the session) are counted and marked `↺`. In `--json` they carry `"system": true`.
- `auto` picks the agent that wrote a session for this directory last. Force the other one with `--source claude` or `--source codex`. With `--transcript`, the format comes from the file.

## Output

Print the script's table to the user as-is, inside a code block. Add one line of comment only if something stands out: one turn dominates the total, a subagent costs more than the main thread, or a model is unpriced.

Read [references/FORMATS.md](references/FORMATS.md) when a number looks wrong, a turn has a strange label, or a model reports as unpriced.

## Files

`scripts/`: `how_much.py` (CLI and source resolution), `claude_source.py`, `codex_source.py`, `usage.py` (token and dollar accounting), `pricing.py` (rate tables), `report.py` (rendering), `common.py`.
