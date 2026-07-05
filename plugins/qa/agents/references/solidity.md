# Solidity Smart Contract Review — Specialization Reference

## Threat profiles

For target discovery, this specialization has an archetype threat library:
`${CLAUDE_PLUGIN_ROOT}/references/specializations/solidity/threats.md` (8 protocol-type profiles,
temporal phases, token-assumption matrix), built on the generic
`${CLAUDE_PLUGIN_ROOT}/references/threat-taxonomy.md` schema. The explorer classifies the protocol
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

### Access Control
- Missing access modifiers on state-changing functions
- Incorrect role checks (using `tx.origin` instead of `msg.sender`)
- Privilege escalation through initialization functions
- Unprotected `selfdestruct` or `delegatecall`

### Integer & Math
- Overflow/underflow in unchecked blocks
- Precision loss in division-before-multiplication
- Rounding direction exploitable by attackers
- Unsafe casting between types

### Oracle & Price Manipulation
- Spot price usage without TWAP protection
- Stale oracle data (missing freshness checks)
- Flash loan-manipulable price sources
- Single oracle dependency without fallback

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

### Logic & Design
- Incorrect accounting (deposit/withdrawal asymmetry)
- Missing invariant checks at function boundaries
- Emergency mechanisms that can be weaponized
- Liquidation logic that leaves bad debt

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
