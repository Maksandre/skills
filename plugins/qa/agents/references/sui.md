# Sui Move Module Review — Specialization Reference

## Review Targets

Each Move module (`.move` files). Prioritize by:
1. Modules managing shared objects with token/coin flows
2. Modules with capability-based access control
3. Modules at protocol boundaries (dynamic field access, package upgrades)
4. Modules implementing custom transfer policies

## Attack Playbook

### Object & Ownership
- Shared object contention — unexpected abort or livelock from concurrent access
- Owned object theft — missing sender/capability checks before transfer
- Wrapping/unwrapping that bypasses transfer policies
- Object ID substitution — passing one valid object where another is expected
- Dynamic field key collision or unauthorized dynamic field access

### Capability & Access Control
- Missing capability witness checks (`&TreasuryCap`, `&AdminCap`)
- Capability leaking through public functions
- Hot potato pattern violations — capability consumed without fulfilling obligation
- One-time witness (OTW) misuse in module initialization

### Coin & Token
- Missing type checks on `Coin<T>` — wrong coin type accepted
- Balance splitting/joining arithmetic errors
- Missing zero-amount checks
- Coin::destroy_zero on non-zero balance
- Custom coin supply manipulation

### Arithmetic & Precision
- Integer overflow in u64/u128 calculations (Move aborts on overflow by default, but logic errors in multi-step calculations still possible)
- Precision loss in rate/price calculations with integer division
- Rounding direction exploitable by attackers
- Off-by-one in range checks or loop bounds

### State & Storage
- Shared object state inconsistency across related fields
- Missing epoch/timestamp freshness checks on oracle data
- Dynamic field orphaning — fields left behind after parent object destroyed
- Version field not checked/incremented during upgrades

### Package Upgrades
- Storage layout changes breaking existing objects
- New functions bypassing constraints from prior versions
- Missing upgrade policy restrictions
- Backward-incompatible changes to public function signatures

### Logic & Design
- Missing invariant checks at function boundaries
- Inconsistent accounting (deposit vs withdrawal paths)
- Flash loan callback not validated
- Emergency/pause mechanisms that can be weaponized
- Clock-dependent logic without tolerance for clock manipulation

## Severity Guidance

- **High**: direct fund loss, unauthorized coin transfers, capability theft enabling drains
- **Medium**: object bricking, griefing with material cost, broken invariants degrading protocol
- **Low**: edge cases requiring unlikely preconditions, issues requiring compromised admin capabilities

### Privileged Account Trust Rule
If an exploit requires admin capability holders to act maliciously, treat as **low** severity. Exception: privilege escalation from lower to higher capability — assess normally.

## Annotation Format

```move
// @qa-review: reviewed 2026-04-09 — object ownership, capability checks, coin safety
// @qa-review: risk — shared object state inconsistency in update_pool
// @qa-review: issue — bug-1712345678901
```
