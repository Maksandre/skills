# House Style (blended Pashov / Trail of Bits)

One finding template. Keep it clear, concise, and easy to read. The examples below use Solidity, but the format is language-agnostic: tag code blocks with the target language and reference files by their real paths.

## Finding template

```markdown
## [H-01] <Sentence-case title that names the bug and its consequence>

**Severity:** High | **Impact:** Medium | **Likelihood:** High
**Type:** Access Control
**Target:** [`src/Vault.sol`](https://github.com/org/repo/blob/<commit>/src/Vault.sol)

### Description

<One sentence stating the flaw.>

<One short paragraph on the relevant mechanism, leading into the snippet.>

```solidity
function assignRole(string memory role, address account, bool add) public {
@>  _requireIsRole(MANAGER_ROLE, msg.sender);
    _assignRole(role, account, add);
}
```

<"However, ..." what actually goes wrong, then the impact in concrete terms:
who loses what, how much, under which path.>

### Exploit Scenario

<Include only when there is a concrete attack. Present tense, named actors,
real numbers, walked step by step to a quantified outcome.>

### Recommendation

<One imperative fix. Use a diff block when the change is concrete.>
```

## Heading and ID

- `## [<S>-<NN>]` where `<S>` is `C` (Critical), `H` (High), `M` (Medium), `L` (Low), or `I` (Informational); `<NN>` is zero-padded, per-severity, restarting at `01` each tier. Order findings Critical to Informational.
- Title: sentence case, no trailing period, 4 to 12 words. State the problem, not a vague label. Bad: "Access control issue". Good: "Manager can re-grant their role to evade removal". Keep code identifiers in backticks with exact casing (`Contract::function`).

## Metadata block

Four compact lines (or fewer). Drop any line that does not apply.

- **Severity** is the headline rating, derived from Impact x Likelihood by the matrix below.
- **Impact** and **Likelihood** are the two axes that justify the severity. Keep them on the headline line so a reader sees the reasoning at a glance.
- **Type** is one short category: Access Control, Data Validation, Arithmetic, Reentrancy, Denial of Service, Logging, Configuration, Cryptography, or similar. Pick the closest.
- **Target** is the affected file(s) as a verified remote permalink (see `links.md`). Multiple files: comma-separated.

### Severity matrix

| | Impact: High | Impact: Medium | Impact: Low |
|---|---|---|---|
| **Likelihood: High** | Critical | High | Medium |
| **Likelihood: Medium** | High | Medium | Low |
| **Likelihood: Low** | Medium | Low | Low |

- **Impact** — High: significant loss of assets or significant harm to a group of users. Medium: moderate loss or moderate harm. Low: minor loss or harm to a small group.
- **Likelihood** — High: realistic on-chain or production conditions, cheap relative to the gain. Medium: conditionally incentivized but still plausible. Low: many or unlikely assumptions, or large stake with little incentive.

## Description

Follow the rhythm: one-sentence flaw summary, then a mechanism paragraph that sets up the code, then the snippet, then "However, ..." and the impact. State impact in concrete terms (exact funds, amount, value, or code path), not "the implications are significant".

Reference code by backticked identifier (`Contract::function`) in prose. Pinpoint the exact bad line inside the snippet with the `@>` marker rather than writing "at line 52" in prose. When you do cite a location, make it a verified remote permalink.

## Code snippets

- Concise. The few lines that prove the bug, not the whole function. Elide irrelevant lines with `// ...`.
- Strip comments that are not evidence. Keep a comment only when it is part of the proof.
- Mark the offending line with a leading `@>`.
- Explicit language tag on every fence, matching the target language.
- Every symbol, path, and line in the block exists on the remote at the target commit, or is defined inside the block itself.

## Exploit Scenario

Only when a concrete attack exists (skip for informational or config findings). Present tense, worked example, not a formal proof. Named actors: the attacker is **Eve**; honest parties are **Alice** and **Bob**. Use real numbers and walk to a quantified result.

> Alice's pool holds 10,000 USDC and 20,000 USDT with an active realign order to sell 5,000 USDT. Eve creates a pool on the same hook with one malicious token, executes the honest pool's pre-hook to credit the hook 5,000 USDT, then runs her malicious post-hook to move that 5,000 USDT into her own pool and withdraws it. She repeats until the honest pool is drained.

## Recommendation

Singular heading, `### Recommendation`. One imperative fix. Open with a verb: Restrict, Ensure, Add, Reset, Validate, Use. Prefer the smallest sufficient form.

- Concrete code change: a `diff` block.

```diff
-    uint256 xyX192 = (x << (128 / y)) << 64;
+    uint256 xyX192 = ((x << 128) / y) << 64;
```

- No diff needed: one sentence ("Restrict this function so only the pool can call it.").
- When the fix carries a general lesson worth stating, add a second line: a short-term targeted fix and a long-term design or process change.

## Worked example (blended, full)

```markdown
## [H-01] Missing token transfer before `island.mint()` reverts every deposit

**Severity:** High | **Impact:** Medium | **Likelihood:** High
**Type:** Data Validation
**Target:** [`src/Burve.sol`](https://github.com/org/repo/blob/4f13876/src/Burve.sol)

### Description

`Burve.mint()` provides liquidity to the island pool without first transferring the underlying tokens it needs.

When liquidity is added to the island pool, the pool pulls tokens from the sender, which is the Burve contract itself.

```solidity
function mint(address recipient, uint128 liq) external {
    for (uint256 i = 0; i < distX96.length; ++i) {
@>      mintRange(ranges[i], recipient, uint128(shift96(liq * distX96[i], true)));
    }
    _mint(recipient, liq);
}
```

However, `mint()` never transfers or approves those tokens before calling into the pool, so the pull fails and every deposit through Burve reverts. Users cannot provide liquidity to the island pool at all.

### Recommendation

Transfer and approve the required tokens before calling `island.mint()`.
```

## What to drop from a raw report

- Internal audit tooling vocabulary and statuses (suspected/reproduced/confirmed, ticket IDs, agent names, internal file names). Translate to plain reviewer-facing language: a test is "a proof of concept", a bug is described by its behavior.
- Several PoCs or scenarios: keep the single worst realistic one.
- Long verbatim source: cut to the proving lines.
- Hedging, filler, and AI tells (see the No-AI-slop section of `SKILL.md`).
