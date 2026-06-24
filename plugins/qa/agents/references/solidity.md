# Solidity Smart Contract Review — Specialization Reference

## Threat profiles

For target discovery, this specialization has an archetype threat library:
`../../references/specializations/solidity/threats.md` (8 protocol-type profiles,
temporal phases, token-assumption matrix), built on the generic
`../../references/threat-taxonomy.md` schema. The explorer classifies the protocol
and consults it; the bug-finder reads it when a target names a protocol archetype.
Identify-and-translate only — never paste its prose into targets or issues.

## Review Targets

Each `.sol` contract file or group of tightly coupled contracts. Prioritize by:
1. Contracts holding user funds (vaults, pools, staking)
2. Contracts with privileged access control (governance, admin functions)
3. Contracts at protocol boundaries (bridges, oracles, routers)
4. Libraries used by multiple contracts

## Attack Playbook

### Reentrancy
- External calls before state updates (CEI violation)
- Cross-function reentrancy via shared state
- Cross-contract reentrancy through callbacks
- Read-only reentrancy affecting view functions used in pricing
- **Caller-supplied callbacks/hooks run by a trusted executor as an arbitrary-execution primitive** — `preHooks`/`postHooks`/`calls[]` arrays a router or settlement contract executes (Seaport, Permit2, FloodPlain, multicall, flash-loan callbacks). The order/permit signature authenticates the *order*, never what the hooks call: a real authenticated hook (or a `permit2` transfer) can be replayed inside an attacker-framed order, and paired pre/post hooks can be run out of order, selectively, or one without the other to drain balances the executor holds between them.

### Access Control
- Missing access modifiers on state-changing functions
- Incorrect role checks (using `tx.origin` instead of `msg.sender`)
- Privilege escalation through initialization functions
- Unprotected `selfdestruct` or `delegatecall`
- **EIP-1271 / `isValidSignature` reused as an authorization oracle** (e.g. decoding the signature as an id and checking it against a stored order hash). Verify it cannot authorize a *different* action carried in caller-supplied calldata that a trusted executor runs — a valid `(id, hash)` must not double as a blanket approval for an inserted `permit2`/transfer call.

### Integer & Math
- Overflow/underflow in unchecked blocks
- Precision loss in division-before-multiplication
- Rounding direction exploitable by attackers
- Unsafe casting between types
- **Fixed-width `toUintN`/`SafeCast` on an externally-influenced quantity** (share price, accumulated index, donation-inflatable ratio) that *reverts* when the value crosses the cast ceiling → a permanent operation/swap brick triggered by a value an attacker (or organic growth) can push past the bound
- **An uninitialized or skipped-branch local** used in math (a `tick`/index left at its zero default when both setting branches are skipped) silently produces a wrong amount — trace every branch that *fails* to assign before use

### Oracle & Price Manipulation
- Spot price usage without TWAP protection
- Stale oracle data (missing freshness checks)
- Flash loan-manipulable price sources
- Single oracle dependency without fallback
- **Truncated/clamped oracles bound *per-block* movement, not *multi-block*** — a manager or whale can move the reference gradually over several blocks/observations and evade the per-step clamp; "manipulation-resistant per step" ≠ "manipulation-resistant"
- **Dual control over manipulation and its defense** — a role (often the auction-won manager) that controls BOTH the price *and* a parameter that suppresses corrective arbitrage (a swap fee set to/near 100%, a pause, a slippage cap) can hold a manipulated price in place risk-free; model the role exercising both at once, and do not assume a configurable `feeMax`/cap is set safely

### State & Storage
- Storage collision in proxy patterns (UUPS, transparent)
- Uninitialized storage pointers
- State inconsistency between related storage variables
- Missing events for critical state changes

### Token Integration
- Missing return value checks on ERC20 transfers (non-standard tokens)
- Fee-on-transfer token assumptions
- Rebasing token balance tracking
- ERC777 callback hooks enabling reentrancy

### Frontrunning & MEV
- Transaction ordering dependence
- Sandwich-attackable swap operations
- Missing slippage protection
- Deadline parameters that are too loose
- **Just-in-time (JIT) liquidity / flash-loaned transient capital** injected right before a state-triggered action (auto-rebalance, reposition, reward snapshot, threshold settlement) and withdrawn right after — the action runs on a balance/ratio the attacker manufactured for one block, then unwinds; ask of every automatic trigger "is the quantity that fires it manufacturable with borrowed capital?"

### Logic & Design
- Incorrect accounting (deposit/withdrawal asymmetry)
- Missing invariant checks at function boundaries
- Emergency mechanisms that can be weaponized
- Liquidation logic that leaves bad debt

### Invariant families for math / accounting (drives the property-fuzzing step)
When a target asserts a math/accounting/conversion property, check the **full family**, not just "no value minted" — and require rounding to favor the protocol on *every* branch of each:
- **Conservation** — `out ≤ in` after fees; no swap/convert mints value; `sum(balances) == totalSupply`; `LP + hook + protocol + affiliate == total fee` with no rounding leak.
- **Reversibility / round-trip** — `A→B→A` (and `deposit→withdraw`, `wrap→unwrap`, `mint→burn`) leaves the actor no better off; a round-trip that returns *more* than it took is a value-mint bug.
- **Parity** — exact-in vs exact-out yield equivalent prices for the same trade; a `preview*`/quoter path equals the effecting path; a curve's `cumulativeAmount` and its `inverseCumulativeAmount` are mutually consistent (the inverse never *overstates* the cumulative).
- **Liveness** — every reachable `(state, amount)` completes; no valid state makes a core op revert/underflow/panic (uninitialized `tick`/index, an `a - b` reachable with `b > a`).
- **Monotonicity** — price moves only the swap direction; an accumulator (`rewardPerToken`, index) is non-decreasing.
- **Boundedness** — share price and any fixed-width cast input stay under their ceiling on any reachable vault/pool state.

## Severity Guidance

- **High**: direct fund loss, permanent fund locking, privilege escalation to drain funds
- **Medium**: temporary fund locking, griefing with material cost, broken invariants that degrade protocol over time
- **Low**: edge cases requiring unlikely preconditions, gas optimization issues that don't affect correctness

### Privileged Account Trust Rule
If an exploit requires a privileged account (owner, admin, multisig) to act maliciously, treat it as **low** severity. Exception: if a lower-privileged role can unilaterally affect a higher-privileged role (privilege escalation), assess normally.

## Lens overlay

Stack signals for the domain-agnostic lenses in `lenses/*.md`. The lens file owns the attack; this row owns *where it surfaces in Solidity*.

| Lens | Solidity signals |
|------|------------------|
| access-control | `onlyOwner`/role modifiers, `tx.origin`, `initializer`, `delegatecall`, `selfdestruct`, a modifier missing on one function in a family |
| arithmetic-precision | `unchecked{}`, div-before-mul, `uint`/`int` casts, share/price math, decimals normalization, fee/interest accrual |
| state-invariant | `totalSupply` vs sum of balances, accounting ledgers, missing post-`require`, paired storage vars |
| asymmetry | deposit/withdraw, mint/burn, borrow/repay, wrap/unwrap — rounding in both directions |
| boundary | first-depositor empty pool, zero address/amount, `<=` vs `<`, array length, uninitialized storage pointers |
| economic | spot price without TWAP, single/stale oracle, flash-loan-movable liquidity, slippage/deadline, MEV ordering |
| execution-trace | CEI violations, reentrancy (cross-function / cross-contract / read-only), ERC777 hooks, try/catch partial failure |
| periphery | non-standard ERC20 (no return / fee-on-transfer / rebasing), inherited libs, proxy/upgrade storage, oracle/bridge adapters |
| first-principles | NatSpec claims vs body, "trusted"/"can't happen" comments, undocumented preconditions in complex math |

## Annotation Format

```solidity
// @qa-review: reviewed 2026-04-09 — reentrancy, access control, integer safety
// @qa-review: risk — unchecked external call in withdraw()
// @qa-review: issue — bug-1712345678901
```
