# Likelihood Rubric — 5-Level Qualitative

Likelihood answers a different question than severity: **how reachable and repeatable is the proven path for a realistic actor?** It is an exploitability axis, independent of how bad the impact is. Report it separately and never fold it into severity.

The scale follows the ISO 31000 / NIST SP 800-30 Rev. 1 five-level style, with both a probability band and a concrete exploitability anchor so the choice is defensible rather than a vibe.

| Level (YAML value) | Probability anchor | Exploitability anchor |
|---|---|---|
| **Almost Certain** (`almost-certain`) | >90% of triggering under normal usage | Anonymous external attacker, no privileges, no special preconditions, no race window, profitable in isolation. CVSS v4.0 AV:N / AC:L / AT:N / PR:N / UI:N. |
| **Likely** (`likely`) | 60–90% | Authenticated but unprivileged user; mild preconditions; modest capital; positive expected value after gas/fees. |
| **Possible** (`possible`) | 40–60% | Requires winning a race, a specific market state, a particular block timing, or a non-trivial transaction sequence. |
| **Unlikely** (`unlikely`) | 10–40% | Requires a specific trusted role acting unknowingly, a rare external event, or capital near the loss threshold. |
| **Almost Impossible** (`almost-impossible`) | <10% | Requires multiple privileged actors to collude, a leaked admin key, sequencer downtime, a 51% attack, or capital exceeding available supply. |

## You MUST justify the level with named factors

A bare level is not acceptable. State which of these drove your choice:

- **Threat agent** — skill required, economic motive, opportunity, size of the population that could attempt it.
- **Access ladder position** (least → most restrictive): anonymous external > authenticated user > privileged role > governance/admin > insider with key access. Where on this ladder does the *minimum* viable attacker sit?
- **Preconditions** — must a specific state, ordering, market condition, or block-level event hold? Are those states reachable under documented operations, or do they require an excluded actor to set up?
- **Capital** — how much must the attacker front relative to the extractable value? A negative-EV attack after fees/gas/slippage is `unlikely` at best.
- **Race / timing window** — is there a window the attacker must win, and how wide is it?
- **Detection / reversibility** — can the attack be paused, upgraded around, or reverted before it pays off? Strong reversibility lowers likelihood.
- **Public-exploit signal** — is exploit code public, is active exploitation observed, is a PoC circulating? FIRST's EPSS percentile is a quantitative proxy when the component has a CVE.

## Interaction with the rest of the verdict

- Likelihood is computed on the **proven** path, not a hypothetical easier one you imagine. If a cheaper attack exists but was not demonstrated, note it as a follow-up rather than scoring it.
- A poc-level downgrade in Phase 7 (the proof never reached production-faithful conditions) is direct evidence for **lower** likelihood — the path you could actually stand up was further from a real attacker's than claimed.
- Likelihood does not move severity and severity does not move likelihood. If you feel pressure to nudge one because the other "looks wrong," that pressure is the signal to keep them apart and let the human combine them.
