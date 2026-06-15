# Solana Program Review — Specialization Reference

## Review Targets

Each Rust program module (Anchor or native). Prioritize by:
1. Programs handling token transfers or SOL movement
2. Programs with PDA-based authority patterns
3. Programs at protocol boundaries (cross-program invocations)
4. Programs with upgrade authority

## Attack Playbook

### Account Validation
- Missing account ownership checks — anyone can pass a fake account
- Missing signer checks on authority accounts
- Missing writable checks on accounts that should be mutated
- Account substitution — swapping one valid account for another of the same type
- Unvalidated PDA seeds allowing address spoofing

### Cross-Program Invocation (CPI)
- Privilege escalation through CPI — invoking programs with elevated signers
- Missing program ID verification on invoked programs
- Reinitialization of accounts through CPI
- Confused deputy — program acts on behalf of wrong authority

### Arithmetic & Precision
- Integer overflow in token amount calculations (Rust doesn't overflow in release by default with checked math, but `unchecked` blocks or manual math can)
- Precision loss in rate/price calculations
- Rounding direction exploitable by attackers
- Unsafe casts between u64/u128/i64

### State & Data
- Account data not zeroed on close (data resurrection)
- Missing discriminator checks (type confusion between accounts)
- Uninitialized account fields used in logic
- State inconsistency across related accounts
- Missing rent-exempt checks

### Token Program
- Missing token mint validation — wrong mint accepted
- Missing authority checks on token accounts
- Associated token account assumptions (ATA vs raw token account)
- Missing close authority checks

### Anchor-Specific
- Incorrect `has_one` constraints
- Missing `constraint` on account relationships
- `init` without proper space calculation
- Account reallocation issues
- `require!` vs `require_keys_eq!` confusion

### Logic & Design
- Missing invariant checks at instruction boundaries
- Inconsistent accounting between deposits and withdrawals
- Oracle staleness not checked
- Emergency/pause mechanisms that can be weaponized

## Severity Guidance

- **High**: direct fund loss, unauthorized token transfers, privilege escalation to drain funds
- **Medium**: account bricking, griefing that costs victims, broken invariants degrading protocol
- **Low**: edge cases requiring unlikely preconditions, issues requiring compromised authority keys

### Privileged Account Trust Rule
If an exploit requires upgrade authority or admin to act maliciously, treat as **low** severity. Exception: privilege escalation from lower to higher role — assess normally.

## Lens overlay

Stack signals for the domain-agnostic lenses in `lenses/*.md`. The lens file owns the attack; this row owns *where it surfaces in Solana programs*.

| Lens | Solana signals |
|------|----------------|
| access-control | missing signer/owner checks, unvalidated PDA seeds, `has_one`/`constraint` gaps, upgrade authority, account substitution |
| arithmetic-precision | `unchecked`/manual math, u64/u128/i64 casts, rate/price precision loss, exploitable rounding |
| state-invariant | state desync across related accounts, accounting totals, missing discriminator/post-condition checks |
| asymmetry | deposit/withdraw and mint/burn instruction pairs, open/close account symmetry |
| boundary | zero amount, empty account data, rent-exempt edge, uninitialized fields, first/last in a loop |
| economic | oracle staleness, single price source, liquidation incentives, ordering of value-moving instructions |
| execution-trace | CPI reentrancy/confused-deputy, instruction ordering, partial-failure state, reinitialization via CPI |
| periphery | invoked-program ID not verified, ATA vs raw token account assumptions, external program/oracle trust |
| first-principles | comments asserting account safety, undocumented seed/authority assumptions, complex multi-account logic |

## Annotation Format

```rust
// @qa-review: reviewed 2026-04-09 — account validation, CPI safety, arithmetic
// @qa-review: risk — missing signer check on update_config
// @qa-review: issue — bug-1712345678901
```
