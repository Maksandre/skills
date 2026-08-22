"""Token rates for both sources, in USD per 1M tokens.

Anthropic bills cache writes and cache reads as separate buckets on top of
input; OpenAI folds a cache hit into input at a discount. Each provider's
lookup below reflects its own model."""

import re
import sys


# --- Pricing ---------------------------------------------------------------
# USD per 1M tokens, keyed by model-id prefix (longest prefix wins).
# Anthropic first-party API rates.
PRICING = {
    "claude-fable-5": (10.0, 50.0),
    "claude-mythos-5": (10.0, 50.0),
    "claude-opus-5": (5.0, 25.0),
    "claude-opus-4-8": (5.0, 25.0),
    "claude-opus-4-7": (5.0, 25.0),
    "claude-opus-4-6": (5.0, 25.0),
    "claude-sonnet-5": (3.0, 15.0),
    "claude-sonnet-4-6": (3.0, 15.0),
    "claude-haiku-4-5": (1.0, 5.0),
}


# Fast mode (`usage.speed == "fast"`) is premium-priced on the models that offer it.
FAST_PRICING = {
    "claude-opus-5": (10.0, 50.0),
    "claude-opus-4-8": (10.0, 50.0),
}


# Promotional rates that apply only to messages timestamped inside the window.
# (model prefix, inclusive-start ISO date, exclusive-end ISO date) -> rates
INTRO_PRICING = [
    ("claude-sonnet-5", "2000-01-01", "2026-09-01", (2.0, 10.0)),
]


CACHE_WRITE_5M = 1.25   # x input rate


CACHE_WRITE_1H = 2.0    # x input rate


CACHE_READ = 0.1        # x input rate


# Server-side tools bill per request, not per token. Adjust if rates change.
SERVER_TOOL_RATES = {
    "web_search_requests": 10.0 / 1000,
    "web_fetch_requests": 0.0,
}


# --- Codex pricing ---------------------------------------------------------
# USD per 1M tokens, keyed by the exact model slug Codex records in
# `turn_context.model`. Matching is exact, not by prefix: "gpt-5.5" is a
# different product from "gpt-5" and must not inherit its rate. A slug with no
# entry still has its tokens counted — the report flags it as unpriced instead
# of guessing. Add rates with --rates SLUG=IN/OUT or by editing this table.
CODEX_PRICING = {
    "gpt-5": (1.25, 10.0),
    "gpt-5-codex": (1.25, 10.0),
    "gpt-5-mini": (0.25, 2.0),
    "gpt-5-nano": (0.05, 0.40),
}


# OpenAI bills a cache hit at a fraction of the input rate and adds no separate
# charge for writing the cache.
CODEX_CACHE_READ = 0.1


def codex_rates_for(model, overrides=None):
    """Return (input_rate, output_rate) per 1M tokens, or None if unknown."""
    slug = (model or "").strip()
    if not slug:
        return None
    if overrides and slug in overrides:
        return overrides[slug]
    return CODEX_PRICING.get(slug)


def parse_rate_overrides(spec):
    """Parse --rates "gpt-5.5=1.25/10,gpt-5.6-sol=2/16" into {slug: (in, out)}."""
    out = {}
    for item in (spec or "").split(","):
        item = item.strip()
        if not item:
            continue
        try:
            slug, rates = item.split("=", 1)
            inp, outp = rates.split("/", 1)
            out[slug.strip()] = (float(inp), float(outp))
        except ValueError:
            sys.exit(f"bad --rates entry {item!r}; expected SLUG=INPUT/OUTPUT")
    return out


def normalize_model(model):
    """Strip a trailing -YYYYMMDD snapshot suffix and any [context] marker."""
    if not model:
        return ""
    m = re.sub(r"\[.*?\]$", "", model)
    return re.sub(r"-\d{8}$", "", m)


def rates_for(model, speed, timestamp):
    """Return (input_rate, output_rate) per 1M tokens, or None if unknown."""
    norm = normalize_model(model)
    keys = sorted((k for k in PRICING if norm.startswith(k)), key=len, reverse=True)
    if not keys:
        return None
    key = keys[0]
    if speed == "fast" and key in FAST_PRICING:
        return FAST_PRICING[key]
    day = (timestamp or "")[:10]
    for prefix, start, end, rate in INTRO_PRICING:
        if key == prefix and day and start <= day < end:
            return rate
    return PRICING[key]
