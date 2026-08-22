"""Token and dollar accounting for one or many API calls."""

from collections import Counter

from pricing import (CACHE_READ, CACHE_WRITE_1H, CACHE_WRITE_5M,
                     CODEX_CACHE_READ, SERVER_TOOL_RATES, codex_rates_for,
                     normalize_model, rates_for)


# --- Usage accounting ------------------------------------------------------

class Usage:
    """Accumulates token counts and dollar cost across API calls."""

    FIELDS = ("input", "cache_write_5m", "cache_write_1h", "cache_read",
              "output", "thinking")

    def __init__(self):
        for f in self.FIELDS:
            setattr(self, f, 0)
        self.cost = 0.0
        self.calls = 0
        self.server_tools = Counter()
        self.unpriced_models = set()
        self.models = Counter()

    def add_message(self, model, usage, timestamp):
        """Add one API response's usage. Caller must de-duplicate by message id."""
        speed = usage.get("speed")
        cache = usage.get("cache_creation") or {}
        w5 = cache.get("ephemeral_5m_input_tokens")
        w1 = cache.get("ephemeral_1h_input_tokens")
        if w5 is None and w1 is None:
            # Older transcripts only carry the flat total; assume the 5m rate.
            w5, w1 = usage.get("cache_creation_input_tokens", 0) or 0, 0

        inp = usage.get("input_tokens", 0) or 0
        read = usage.get("cache_read_input_tokens", 0) or 0
        out = usage.get("output_tokens", 0) or 0
        details = usage.get("output_tokens_details") or {}

        self.calls += 1
        self.input += inp
        self.cache_write_5m += w5 or 0
        self.cache_write_1h += w1 or 0
        self.cache_read += read
        self.output += out
        self.thinking += details.get("thinking_tokens", 0) or 0
        self.models[normalize_model(model)] += 1

        for name, count in (usage.get("server_tool_use") or {}).items():
            if count:
                self.server_tools[name] += count
                self.cost += count * SERVER_TOOL_RATES.get(name, 0.0)

        rate = rates_for(model, speed, timestamp)
        if rate is None:
            self.unpriced_models.add(model or "unknown")
            return
        in_rate, out_rate = rate
        self.cost += (
            inp * in_rate
            + (w5 or 0) * in_rate * CACHE_WRITE_5M
            + (w1 or 0) * in_rate * CACHE_WRITE_1H
            + read * in_rate * CACHE_READ
            + out * out_rate
        ) / 1_000_000

    def add_codex_call(self, model, last, rates=None):
        """Add one Codex API call from a token_count event's last_token_usage.

        Codex reports OpenAI-style counts, which differ from Anthropic's in two
        ways that matter here: cached_input_tokens is a *subset* of
        input_tokens rather than a separate bucket, and reasoning tokens are
        already inside output_tokens.
        """
        total_in = last.get("input_tokens", 0) or 0
        cached = last.get("cached_input_tokens", 0) or 0
        written = last.get("cache_write_input_tokens", 0) or 0
        out = last.get("output_tokens", 0) or 0
        fresh = max(0, total_in - cached - written)

        self.calls += 1
        self.input += fresh
        self.cache_read += cached
        self.cache_write_5m += written
        self.output += out
        self.thinking += last.get("reasoning_output_tokens", 0) or 0
        self.models[model or "unknown"] += 1

        rate = codex_rates_for(model, rates)
        if rate is None:
            self.unpriced_models.add(model or "unknown")
            return
        in_rate, out_rate = rate
        self.cost += (
            fresh * in_rate
            + written * in_rate          # cache writes carry no surcharge
            + cached * in_rate * CODEX_CACHE_READ
            + out * out_rate
        ) / 1_000_000

    def merge(self, other):
        for f in self.FIELDS:
            setattr(self, f, getattr(self, f) + getattr(other, f))
        self.cost += other.cost
        self.calls += other.calls
        self.server_tools += other.server_tools
        self.unpriced_models |= other.unpriced_models
        self.models += other.models
        return self

    @property
    def total_tokens(self):
        return sum(getattr(self, f) for f in self.FIELDS if f != "thinking")

    def to_dict(self):
        d = {f: getattr(self, f) for f in self.FIELDS}
        d.update(api_calls=self.calls, total_tokens=self.total_tokens,
                 cost_usd=round(self.cost, 6),
                 models=dict(self.models),
                 server_tools=dict(self.server_tools))
        if self.unpriced_models:
            d["unpriced_models"] = sorted(self.unpriced_models)
        return d
