---
name: how-much
description: Report the token usage and dollar cost of recent turns in this Claude Code session — or in a Codex session for the same directory — broken down by turn, model, tool, and subagent. Use when the user asks "how much did that cost", "how many tokens did you use", "/how-much N", or wants a spend breakdown of the last N messages.
allowed-tools: Bash
---

# how-much

Prints what the last N turns of this session actually cost: tokens by category
(fresh input, cache writes, cache reads, output/thinking), dollar cost per turn
and in total, which tools ran, and every subagent spawned along the way.

## Usage

Run the script from the project directory of the session being measured,
using this skill's own base directory (injected when the skill loads):

```bash
python3 <skill-base-dir>/scripts/how_much.py <N>
```

In this repo that resolves to `skills/how-much/scripts/how_much.py`.

`<N>` is how many recent turns to report. `/how-much 2` → `<N>` is `2`.
If the user gave no number, use `1`. `all` reports the entire session.

Options:

| Flag | Effect |
|---|---|
| `--json` | machine-readable output instead of the table |
| `--session ID` | measure a specific session id (default: newest for this cwd) |
| `--transcript PATH` | measure an explicit `.jsonl` transcript or Codex rollout |
| `--cwd DIR` | project directory to resolve the session from |
| `--include-forks` | Claude only: also count abandoned branches (rewinds, re-submitted prompts) |
| `--source` | `auto` (default), `claude`, or `codex` — see below |
| `--rates` | Codex only: `SLUG=IN/OUT,...` USD per 1M tokens for unpriced models |

## What counts as a "turn"

One turn = one user prompt plus every API call, tool call, and subagent that ran
before the next user prompt. The turn that invoked `/how-much` is excluded — it
has not finished being billed yet — so `-1` is the previous exchange.

The harness also starts turns on its own — a background agent finishing wakes
the session and bills a full API call. Those are real spend, so they are
reported, but marked `↺` and labelled from the notification's `<summary>`
rather than from raw XML. In `--json` they carry `"system": true`.

## Sources

`auto` measures whichever agent wrote a session for this directory most
recently — the one you just came out of. Force the other with
`--source claude` / `--source codex`; with `--transcript` the format is
detected from the file itself. When the chosen source has nothing billed, the
error names the other one if it has a session here.

## Reading the output

Print the script's table to the user as-is inside a code block. Add a one-line
takeaway only if something stands out (a turn dominating the total, a subagent
costing more than the main thread, an unpriced model).

Read [references/FORMATS.md](references/FORMATS.md) when a number looks wrong,
when a turn is labelled oddly, or when a model reports as unpriced: it covers
both transcript formats, the de-duplication each one needs, and the rate tables.

## Layout

`scripts/` is split by concern: `how_much.py` (CLI and source resolution),
`claude_source.py`, `codex_source.py`, `usage.py` (token and dollar
accounting), `pricing.py` (both rate tables), `report.py` (rendering),
`common.py`.
