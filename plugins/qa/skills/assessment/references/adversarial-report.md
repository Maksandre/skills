# Adversary Report — Output Format

Each adversary (skeptic and advocate) writes **one** report file to the path handed to it in its invocation prompt — by convention `.qa/tmp/assessment/<issue-stem>.<skeptic|advocate>.md` (create the directory if needed). The arbiter reads both files; they never touch the issue file. Keep it terse — paste only decisive evidence, not whole traces.

The report has two parts: a **verdict block** (the adversary echoes this block as its final message to the arbiter) and the **body** (full argument, lives only in the file).

```markdown
---
role: <skeptic | advocate>
issue: <issue filename>
verdict: <confirmed | challenged>
severity: <critical | high | medium | low>
likelihood: <almost-certain | likely | possible | unlikely | almost-impossible>
cvss: <full vector string + version>
poc-level: <0 | 1 | 2>
decision-tree-node: <the node from validity-decision-tree.md you stopped on>
flags: <comma-separated: fabrication, unreachable, excluded-actor, contradiction, trust-mode-cap, no-victim, escalation-found, wider-blast, weaker-precondition, none>
---

## Reasons
<A NUMBERED list. Each reason is one claim + its checkable evidence. Format every reason as:>

1. **<one-line claim>** — Evidence: <file:line quoted, OR exact command + key output excerpt, OR trace lines>. <one sentence on why this moves status/severity/likelihood.>

<Mark any reason you could NOT verify with executed or source-level evidence as `[unverified]` at the start of the claim. The arbiter discards [unverified] reasons — include them only to flag a lead, never to move a rating.>

## Independent Verification Done
- Source re-read: <files:lines you actually opened>
- PoC re-run: <commands you ran + green/red per test>
- Action-state differential: <before → after for the invariant; or "not reproduced">
- Fabrication check: <skeptic: result of the 22-item audit — items triggered with PoC line, or "clean". advocate: confirmation your cited PoC result is real, not a fabrication you'd be standing on.>
- Honesty note: <skeptic: any kill reason you considered but dropped as unprovable. advocate: any escalation you wanted but couldn't substantiate. "none" is fine.>

## Strongest opposing point
<The single strongest point for the OTHER side that you ran into — surfaced, not argued. You do not rebut it; you name it so the arbiter sees you met it, and the opposite agent will develop it. "none seen" is a valid answer, but a debate with no opposing point is rarely credible.>
```

## Stance rules

- **Skeptic** flags lean toward: `fabrication`, `unreachable`, `excluded-actor`, `contradiction`, `trust-mode-cap`, `no-victim`. Its job is to push verdict toward `challenged` and severity/likelihood DOWN — but only on surviving evidence.
- **Advocate** flags lean toward: `escalation-found`, `wider-blast`, `weaker-precondition`. Its job is to push verdict toward `confirmed` and severity/likelihood UP — but every escalation needs executed or source-level proof; speculation is `[unverified]`.
- Both: a reason without checkable evidence is worthless to the arbiter. Quantity of reasons does not win — surviving, decisive evidence does.
