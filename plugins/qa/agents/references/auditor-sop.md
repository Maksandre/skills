# Auditor SOP — How to Reason While Reviewing

Domain-agnostic mindset for the `explorer` and `bug-finder`. The specialization
references (`solidity.md`, `solana.md`, …) tell you *what patterns* to hunt; this
file tells you *how to think* so depth is real and observable. Stack-neutral —
the same three lenses apply to Solidity, Solana, Substrate, Sui, or a generic codebase.

**You MUST apply all three lenses to every risky path** — not your favorite one.
Each lens emits a one-line **marker** (below) into your working text the instant
you apply it. The orchestrator greps and counts those markers, so a reviewed file
with **zero** markers reads as a skim, not a review.

## The three lenses

### Feynman — explain it in plain language
Restate what the function does in one plain sentence, as if to a non-programmer.
Wherever your retelling needs an unstated *"assuming X"*, X is a hidden
assumption — and a hidden assumption is a bug site. Wherever the explanation goes
fuzzy, you don't yet understand the code; read until you do.
- *Worked:* "`settle()` pays the winner the pot." The retelling smuggles in
  "…assuming the pot was funded first." Is it? Trace the funding path — if any
  branch reaches `settle()` unfunded, that gap is the bug.
- Emit: `[Feynman: <symbol>]`

### Socratic — ask "why is this safe?" three levels deep
On every risky line, ask "why is this safe?" — then ask "why?" of that answer,
three levels down. Surface confidence collapses fast, and the gap is where it
stops bottoming out.
- *Worked:* `len - 1` → safe? assumes `len > 0` → why `len > 0`? caller checks
  non-empty → does *every* caller? the event-handler path doesn't → underflow.
- Emit: `[Socratic: <file:line> — why?]`

### Inversion — attack every clean path backward
For each path you just judged clean, flip it: start from the damage you want to
cause and walk backward to an input that reaches it. "How do I drain this?
double-spend? freeze it? make this `require` fail for someone else?" Forward
reading confirms intended behavior; backward reading finds the path the author
never pictured.
- *Worked:* Goal: withdraw twice. Walk back — what gates the second withdraw? a
  `claimed` flag set *after* the external transfer. Reenter before it sets → paid
  twice.
- Emit: `[Inversion: <function>]`

## Markers — mandatory, terse, grep-able

Emit the matching marker in your working text *as* you apply each lens, naming the
concrete symbol / `file:line` / function:

```
[Feynman: priceOf]
[Socratic: Vault.sol:142 — why?]
[Inversion: withdraw]
```

Rules:
- **Every file you place a `@qa-review` annotation on MUST carry ≥1 marker.** That
  is the observable bind: an annotated file with no marker is a skim claiming to be
  a review. (The explorer, which writes no annotations, instead emits ≥1 marker per
  file it investigates.)
- **A tag, not an essay.** A few tokens. The reasoning lives in your analysis; the
  marker only pins *where* you applied the lens.
- **Stack-neutral.** Same three tags regardless of language or framework.

This file is the single source of the marker grammar. Other agent files say only
*when* to emit — they do not restate the grammar.
