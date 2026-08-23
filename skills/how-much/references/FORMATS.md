# Formats, de-duplication, and rates

Read this when a number looks wrong, a turn has a strange label, or a model reports as unpriced.

## Claude Code transcripts

Path: `~/.claude/projects/<encoded-cwd>/<session-id>.jsonl`. Subagents: `<session-id>/subagents/agent-*.jsonl`.

1. One API response is written as several JSONL lines — one per content block (thinking, text, each tool_use) — and every line repeats the same `usage`. The script de-duplicates on `message.id`. Summing raw lines over-counts by 2–4×.
2. The transcript is a tree, not a list. Rewinds and re-sent prompts leave dead branches. The script walks `parentUuid` back from the newest entry to find the live conversation. `--include-forks` counts the dead branches too.
3. Subagents live in their own files. They link to a turn by the `Agent`/`Task` `tool_use` id (`agent-*.meta.json` → `toolUseId`) or by the parent's `toolUseResult.agentId`. Nested agents follow `parentAgentId`.

## Codex rollouts

Path: `~/.codex/sessions/YYYY/MM/DD/rollout-<ts>-<session-id>.jsonl`. The path has no project name, so rollouts match on `session_meta.cwd`.

1. Usage comes as its own record. `event_msg`/`token_count` holds `last_token_usage` for the call plus a cumulative `total_token_usage`. Codex re-sends the snapshot when a turn starts, so an event that does not raise the cumulative total is a repeat and is dropped.
2. `cached_input_tokens` is part of `input_tokens`, and reasoning tokens are part of `output_tokens`. The reader subtracts both before costing, so the Input column is always fresh tokens.
3. Turn starts differ by mode. Interactive runs emit `event_msg`/`user_message` per prompt; `codex exec` runs do not, so the reader falls back to user-role `response_item`s and skips injected wrappers (`<skill>`, `<environment_context>`, the AGENTS.md preamble).

The model comes from the newest `turn_context`. Agents from `spawn_agent` count as tool calls, but their tokens are not attributed — they are not in the parent rollout.

Check: summed per-call usage equals the rollout's own `total_token_usage`.

## Rates

Claude rates: `PRICING` in `scripts/pricing.py`, in USD per 1M tokens.

- Cache writes: 1.25× input for a 5-minute TTL, 2× for a 1-hour TTL (the script reads the split from `usage.cache_creation`).
- Cache reads: 0.1× input.
- Fast mode (`usage.speed == "fast"`) uses `FAST_PRICING`. Time-limited promo rates in `INTRO_PRICING` apply by message timestamp.
- Thinking tokens are already inside `output_tokens`: reported apart, not added twice.

Edit `PRICING`, `FAST_PRICING`, or `INTRO_PRICING` when rates change. A model with no entry still has its tokens counted and is reported as unpriced.

Codex rates: `CODEX_PRICING` in the same file, matched on the **exact** model slug, never by prefix — `gpt-5.5` must not inherit `gpt-5` rates. Cache hits: 0.1× input. Cache writes: no extra cost. Only the gpt-5 family has rates; add newer models to the table, or pass `--rates gpt-5.5=1.25/10`.
