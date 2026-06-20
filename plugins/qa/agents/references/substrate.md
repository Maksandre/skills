# Substrate / FRAME Pallet Review — Specialization Reference

> Bug taxonomy adapted from Trail of Bits' "building-secure-contracts" substrate
> vulnerability guidance (https://github.com/trailofbits/skills), licensed
> CC BY-SA 4.0. This file is an adaptation and is likewise offered under CC BY-SA 4.0.

## Review Targets

Each FRAME pallet (`#[frame_support::pallet]` module) or runtime aggregation. Prioritize by:
1. Pallets that move balances or mint/burn tokens (`Currency`, `fungibles`, custom ledgers)
2. Dispatchables guarded by privileged origins (force/admin/pause/emergency, `sudo`)
3. Pallets exposing unsigned transactions (`#[pallet::validate_unsigned]`, off-chain workers)
4. Runtime origin wiring and `construct_runtime!` (where origin/sudo config lives)

## Attack Playbook

### Origin & Authorization
- `ensure_signed` used where `ensure_root` / a custom `ForceOrigin` / `AdminOrigin` is required — any signed account can invoke a privileged op
- Missing origin check entirely on a force/admin/pause/emergency dispatchable
- Misconfigured origin hierarchy in the runtime (an `EnsureOrigin` that accepts more than intended)
- `pallet_sudo` left enabled in a production runtime
- A capability/role check that gates the wrong resource

### Arithmetic & Math
- Raw `+ - * /` in dispatchables — wraps silently in release builds, enabling balance/supply inflation
- Missing `checked_*` / `saturating_*` (or `ensure!` guards) on user-influenced math
- Unsafe `as u*` / `as i*` casts that truncate (e.g. `u128 as u64`)
- Precision loss in rate/share/fee math; rounding direction an attacker can choose

### Panics & DoS
- `unwrap()` / `expect()` on values an attacker can make `None`/`Err` — panics halt block production and can crash nodes
- Unchecked slice/array indexing (`v[i]`) without a prior bounds `ensure!`
- Division / modulo without a zero-divisor check
- Missing `ensure!` validation on user input before it reaches fallible code

### Weights & Fees
- Fixed/undersized weight on a variable-cost or unbounded operation → spam DoS for near-free
- Unbounded input vectors / unbounded iteration over storage in a dispatchable
- Weight annotations not backed by benchmarking, or drifted from the actual logic
- Expensive logic reachable on a cheap/free path

### Storage & State Integrity
- Storage mutated **before** validation (verify-first, write-last violation) — writes persist when a later check fails
- Missing `#[transactional]` (or pre-v0.9.25 runtime) so a failed dispatchable leaves partial writes
- Events emitted before the operation actually succeeds
- Desync between paired storage items (a map and its aggregate/count)

### Migrations & runtime upgrades
- **Unwired migration (dead code that silently no-ops).** A `pub` migration fn that is unit-tested but **absent from every `on_runtime_upgrade` hook and the runtime `Migrations` tuple** never runs — its state fold (map rename, deprecated-storage cleanup, reserve carry-over) silently never happens. Reading the migration body proves nothing about whether it executes. **For every migration target, grep the runtime + pallet `hooks.rs` for the migration fn name; zero call-sites outside its own module and `#[cfg(test)]`/`tests/` → file it as a bug.** Impact = whatever the fold was meant to do is never applied (orphaned/stranded storage, un-migrated value), recoverable only by a later wiring fix.
- **Value-representation migration without before/after EQUIVALENCE.** Conservation (no net value leak) is **not** the same property as equivalence (the post-migration observable reproduces the pre-migration value). A migration that re-encodes a price/weight/reserve can conserve total value while making the *observable* (e.g. AMM spot price) jump discontinuously. **For any migration that transforms a value representation, verify the post-migration observable equals the pre-migration one across the WHOLE input domain — explicitly including clamp / fallback / saturating-cast / default-on-out-of-range branches** (e.g. a weight clamped to `[0.01,0.99]` that falls back to `0.5/0.5` collapses price for out-of-range subnets). A project test that exercises the fallback path is a strong signal the fallback is reachable in production.
- Migration not idempotent / no `HasMigrationRun` guard → double-applied on re-run; unbounded `clear_prefix`/`translate` in one block → over-weight upgrade.

### Unsigned Transactions
- `validate_unsigned` that does minimal/no parameter validation — open spam surface
- No replay protection (missing nonce / epoch / `provides`+`longevity` tagging)
- Unauthenticated source accepted as trusted
- Choosing unsigned over signed transactions without justification

### Randomness
- `pallet_randomness_collective_flip` used for anything value-bearing — it is collusible/predictable
- `random_seed()` / `random()` called without a distinct `subject`, so all consumers share entropy
- No use of a stronger source (e.g. `pallet_babe::RandomnessFromOneEpochAgo`) where outcomes carry value

### Logic & Design
- Deposit/withdraw, reserve/unreserve, lock/unlock, mint/burn pairs that don't round-trip
- Missing invariant checks at dispatchable boundaries
- `on_initialize` / `on_finalize` hooks doing unbounded or panic-prone work
- Emergency/pause mechanisms that can be weaponized

## Detection signals & fix idioms

For each class: what to grep for, the vulnerable idiom, and the shape of the fix. Grep tells surface candidates — every hit still needs a manual read for context and reachability.

### Arithmetic overflow
- **Grep tells:** `+ - * /` applied to `balance`/`amount`/`price`/`value`/`reward` without a `checked_`/`saturating_` wrapper; `as u64` / `as u128` / `as u32` casts on runtime values.
- **Vulnerable → fixed:**
  ```rust
  balance = balance - amount;              // wraps in release
  let total = price * quantity;
  let small = value as u32;                // silent truncation
  // →
  balance = balance.checked_sub(amount).ok_or(Error::<T>::Underflow)?;
  let total = price.checked_mul(quantity).ok_or(Error::<T>::Overflow)?;
  let small: u32 = value.try_into().map_err(|_| Error::<T>::Overflow)?;
  ```

### Panic / DoS
- **Grep tells:** `.unwrap()`, `.expect(`, indexing `[i]` / `[i as usize]`, and `/` or `%` with no prior zero check — all reachable from a dispatchable.
- **Vulnerable → fixed:**
  ```rust
  let v = validators[index as usize];      // panics out of bounds
  let d = Self::parse(&data).unwrap();     // panics on Err
  let r = numerator / denominator;         // panics on zero
  // →
  let v = validators.get(index as usize).ok_or(Error::<T>::OutOfBounds)?;
  let d = Self::parse(&data).map_err(|_| Error::<T>::BadData)?;
  ensure!(denominator != 0, Error::<T>::DivisionByZero);
  ```

### Weights & fees
- **Grep tells:** `#[pallet::weight(<literal>)]` or `#[pallet::weight(0)]` on a dispatchable that then `for … in x.iter()`s; a `Vec<_>` parameter with no max-length `ensure!`.
- **Vulnerable → fixed:**
  ```rust
  #[pallet::weight(10_000)]                 // fixed, but cost scales with items
  fn process(origin, items: Vec<Item>) { for i in items.iter() { expensive(i) } }
  // →
  #[pallet::weight(T::DbWeight::get().reads_writes(items.len() as u64, items.len() as u64))]
  fn process(origin, items: Vec<Item>) {
      ensure!(items.len() as u32 <= T::MaxItems::get(), Error::<T>::TooManyItems);
      // …prefer benchmarked weights over hand estimates
  }
  ```

### Migrations
- **Grep tells (unwired):** for each `pub fn migrate_*`, `grep -rn "<fn_name>" --include=*.rs runtime pallets | grep -vE "/<own_module>.rs|tests"`. If the only hits are its own `mod` declaration and tests, it is **never called** → bug. Cross-check the runtime `Migrations` tuple in `runtime/src/lib.rs` and every `on_runtime_upgrade` in `*/hooks.rs`.
- **Grep tells (equivalence):** a migration reading a price/weight/reserve source and writing a new representation, with a `clamp`/`min`/`max`/`unwrap_or`/`saturating_` on the derived value — the clamp/fallback branch is where the observable diverges. Assert old-observable == new-observable on inputs that hit the fallback, not just on the in-range default.

### Verify-first, write-last
- **Grep tells:** `::mutate(` / `::put(` / `deposit_event(` appearing **before** the `ensure!` / `?` that validates the call; a fallible dispatchable with no `#[transactional]` on a pre-v0.9.25 runtime.
- **Vulnerable → fixed:** validate everything first, then write, then emit — or wrap the body in `#[transactional]` so a later failure rolls writes back.
  ```rust
  <Count<T>>::mutate(|c| *c += 1); ensure!(reward > 0, Error::<T>::Zero);   // write persists on error
  // →
  let reward = Self::calculate()?; ensure!(reward > 0, Error::<T>::Zero);
  <Count<T>>::mutate(|c| *c += 1);
  Self::deposit_event(Event::Claimed { reward });
  ```

### Unsigned transactions
- **Grep tells:** `validate_unsigned`, `ensure_none(origin)`, `ValidTransaction::…build()` / `with_tag_prefix(` with no signature check, no current-block check, and no unique `provides` tag.
- **Vulnerable → fixed:** verify the payload's signature, bind it to the current block (reject `Stale`), and give each a unique replay tag.
  ```rust
  ensure!(signature.verify(&payload, &public), InvalidTransaction::BadProof);
  ensure!(block_number == <frame_system::Pallet<T>>::block_number(), InvalidTransaction::Stale);
  ValidTransaction::with_tag_prefix("Example").and_provides((b"price", block_number).encode())…
  ```
  Prefer a **signed** extrinsic unless unsigned is genuinely required.

### Randomness
- **Grep tells:** `pallet_randomness_collective_flip`, `.random_seed()`, or a `type Randomness =` binding that isn't BABE-backed.
- **Vulnerable → fixed:**
  ```rust
  type Randomness = pallet_randomness_collective_flip::RandomnessCollectiveFlip; // collusible
  let r = T::Randomness::random_seed();                                          // shared entropy
  // →
  type Randomness = pallet_babe::RandomnessFromOneEpochAgo<Runtime>;
  let (r, _) = T::Randomness::random(&b"lottery"[..]);                           // per-subject
  ```
  Never use on-chain randomness for cryptographic key material.

### Bad origin
- **Grep tells:** `ensure_signed(origin)` inside a `force_*` / `set_*` / `pause` / `emergency` / `admin` dispatchable, or immediately before a privileged `::put`/`mutate`; `pallet_sudo` wired into a production runtime.
- **Vulnerable → fixed:**
  ```rust
  let _who = ensure_signed(origin)?; <SystemPaused<T>>::put(true);   // any signed account can pause
  // →
  ensure_root(origin)?;                          // or:
  T::ForceOrigin::ensure_origin(origin)?;        // custom privileged origin
  let from = ensure_signed(origin)?;             // ensure_signed only for user-level ops
  ```

## Severity Guidance

- **High**: balance/supply inflation via overflow, node-crash DoS from a reachable panic, unauthorized privileged action via a bad-origin check, spam DoS from underweighted operations
- **Medium**: state corruption from write-before-verify, unsigned-tx spam/replay, griefing with material cost, broken invariants that degrade the chain over time
- **Low**: weak randomness with limited practical leverage, edge cases needing unlikely preconditions, issues requiring an already-compromised privileged key

### Privileged Account Trust Rule
If an exploit requires a privileged origin (root, `sudo`, a council/`ForceOrigin`, admin) to act maliciously, treat it as **low** severity. Exception: if a lower-privileged origin can unilaterally reach a higher-privileged action (privilege escalation), assess normally.

## Lens overlay

Stack signals for the domain-agnostic lenses in `lenses/*.md`. The lens file owns the attack; this row owns *where it surfaces in Substrate/FRAME*.

| Lens | Substrate signals |
|------|-------------------|
| access-control | `ensure_signed` where `ensure_root`/`ForceOrigin`/`AdminOrigin` is needed, missing origin check on force/admin ops, `pallet_sudo` in production, misconfigured `EnsureOrigin`; **caller/relayer-controlled fields that sit OUTSIDE the signed payload** — a `verify(order.encode())` that signs the inner struct while an outer wrapper field (`partial_fill`, fee, deadline) is unsigned and consumed via `unwrap_or(default)` |
| arithmetic-precision | raw `+ - * /` in dispatchables, missing `checked_*`/`saturating_*`, truncating `as u*`/`as i*` casts, share/fee/rate math |
| state-invariant | write-before-verify, missing `#[transactional]`, event emitted before success, map vs aggregate desync, post-`ensure!` gaps; **unwired migration (never called) and value-representation migration without before/after equivalence on clamp/fallback branches** |
| asymmetry | deposit/withdraw, reserve/unreserve, lock/unlock, mint/burn pairs — rounding in both directions |
| boundary | unchecked `v[i]`, empty vec, zero-divisor, unbounded input vectors, first/last loop iteration, uninitialized storage default |
| economic | weight vs real cost (spam economics), undersized fees, unbounded storage iteration, value-bearing use of weak randomness |
| execution-trace | dispatch ordering, `ensure!` placement, partial writes on the error path, nested/loosely-coupled calls, `on_initialize`/`on_finalize` hooks |
| periphery | `validate_unsigned` input trust, randomness source (`collective_flip`), off-chain-worker inputs, cross-pallet `Config` dependencies |
| first-principles | comments asserting "cannot overflow"/"trusted origin", undocumented weight assumptions, complex math claimed safe without proof |

## Annotation Format

```rust
// @qa-review: reviewed 2026-04-09 — origin checks, checked arithmetic, weights, panic safety
// @qa-review: risk — ensure_signed on force_set_balance dispatchable
// @qa-review: issue — bug-1712345678901
```
