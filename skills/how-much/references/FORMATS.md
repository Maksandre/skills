# Formats, de-duplication, and rates

Reference for `how-much`. Read when a number looks wrong, a turn is labelled
oddly, or a model reports as unpriced.

## Claude Code transcripts

`~/.claude/projects/<encoded-cwd>/<session-id>.jsonl`, plus per-agent
transcripts in `<session-id>/subagents/agent-*.jsonl`. Three properties of that
format drive the implementation:

1. **One API response is written as several JSONL lines** — one per content
   block (thinking, text, each tool_use) — and every line repeats an identical
   copy of `usage`. The script de-duplicates on `message.id`; summing lines
   naively over-counts by 2–4×.
2. **The transcript is a tree, not a list.** Rewinds and re-submitted prompts
   leave abandoned siblings behind. The script walks `parentUuid` back from the
   newest entry to reconstruct the live conversation, so dead branches are not
   billed to the visible turns (`--include-forks` counts them anyway).
3. **Subagents live in their own files.** They are linked to a turn through the
   `Agent`/`Task` `tool_use` id (`agent-*.meta.json` → `toolUseId`) or the
   parent's `toolUseResult.agentId`, and nested agents are followed through
   `parentAgentId`, so a subagent that spawns subagents is fully attributed.

## Codex rollouts

`~/.codex/sessions/YYYY/MM/DD/rollout-<ts>-<session-id>.jsonl`. The directory
does not encode the project, so rollouts are matched on `session_meta.cwd`.
Three differences from the Claude format drive that reader:

1. **Usage arrives as its own record.** `event_msg`/`token_count` carries a
   `last_token_usage` for the call plus a cumulative `total_token_usage`. Codex
   also re-emits the current snapshot when a turn starts, so an event that does
   not advance the cumulative total is a repeat, not a call — dropping those is
   the analogue of de-duplicating on `message.id`.
2. **Cached input is part of input.** `cached_input_tokens` is a subset of
   `input_tokens` (Anthropic reports the two separately), and reasoning tokens
   sit inside `output_tokens`. The reader subtracts before costing, so the
   report's Input column is fresh tokens in both worlds.
3. **Turn boundaries differ by mode.** Interactive runs emit
   `event_msg`/`user_message` per prompt; `codex exec` runs do not, so those
   fall back to user-role `response_item`s, skipping injected wrappers
   (`<skill>`, `<environment_context>`, the AGENTS.md preamble).

The model comes from the most recent `turn_context`. Sub-agents spawned with
`spawn_agent` are counted as tool calls but their tokens are not attributed —
they are not in the parent rollout.

Validation: summed per-call usage reproduces a rollout's own cumulative
`total_token_usage` exactly.

## Pricing model

Claude rates live in `PRICING` in `scripts/pricing.py`, in USD per 1M tokens. Cache writes bill at 1.25× input for a 5-minute TTL and 2× for a 1-hour
TTL (the script reads the actual TTL split from `usage.cache_creation`); cache
reads bill at 0.1× input. Fast mode (`usage.speed == "fast"`) uses its own
premium rates, and time-windowed promotional rates apply based on the message
timestamp. Thinking tokens are already inside `output_tokens` — they are
reported separately but not added twice.

Edit `PRICING`, `FAST_PRICING`, or `INTRO_PRICING` when rates change. A model
with no entry still has its tokens counted; the report flags it as unpriced
rather than guessing a number.

Codex rates live in `CODEX_PRICING` in the same file and are matched on
the **exact** model slug, never by prefix — `gpt-5.5` is a different product
from `gpt-5` and must not inherit its price. Cache hits bill at 0.1× input and
cache writes carry no surcharge. Only the gpt-5 family has rates on file;
anything newer reports as unpriced until you add it, either in that table or
per-run: `--rates gpt-5.5=1.25/10`.
