# Domain Overlay — Sui Move Modules

The general-purpose core applies. This overlay adds the Sui/Move-specific bug taxonomy, excluded-actor defaults, and fabrication tells unique to the object-centric Move model. Re-use the Immunefi-style severity anchors and the High-vs-Medium "hand-wavy hypotheticals" hinge from `solidity.md`; only the bug classes and test primitives differ.

## What Move's type system already prevents

Move gives you guarantees EVM/Solana don't, and a credible finding must respect them — assuming one of these is broken is usually a misread (Phase 1) rather than a bug:

- No reentrancy in the EVM sense (no dynamic dispatch to arbitrary external code mid-call).
- Resources cannot be copied or silently dropped — abilities (`copy`, `drop`, `store`, `key`) are enforced by the type checker.
- Integer overflow aborts the transaction by default.

So Sui bugs cluster in **logic, access, and object-ownership** rather than low-level memory or reentrancy.

## Recurring high-impact bug classes

- **Ownership / transfer errors** — an object transferred to the wrong address, made `public_transfer`-able when it should be owned, or a shared object mutated without the intended capability.
- **Capability misuse** — the `Capability` pattern is Sui's main authorization primitive; a function that accepts a capability by value/ref without checking it gates the right resource, or that lets an attacker mint/forge a capability, is the core access-control bug.
- **Shared-object consensus races** — two transactions on a shared object whose ordering the attacker can influence (Sui's analogue of front-running).
- **`public` function exposure** — an `entry`/`public` function that should have been internal, callable directly to bypass an intended flow.
- **Object ID / dynamic-field confusion** — wrong dynamic-field key, or attacker-controllable child-object attachment.
- **Coin / Balance accounting** — split/join/merge logic that leaks or double-counts value; rounding across deposit/withdraw.
- **Oracle / price** — same spot-vs-TWAP, staleness issues as elsewhere.

## Excluded-actor defaults (node 3)

Reject unless scope makes the actor untrusted: the package upgrade authority / `AdminCap` holder acting maliciously; an attacker needing a leaked capability or admin key with no bug to obtain it; validator-level reordering where out of scope; another protocol's failure the attacker doesn't cause.

## Fabrication tells — Sui / Move harness

When a green result (`sui move test` / `test_scenario`) hinges on these, map to the checklist:

- **Minting a `Capability`/`AdminCap` directly in the test** and using it to authorize the attack, standing in for a capability the attacker cannot actually hold (#6/#7) — the Move analogue of pranking `admin`. A real attack must show how an unprivileged sender obtains the capability.
- **Constructing an object with attacker-chosen fields/owner** via test-only constructors that no public entry path produces (#1/#3).
- **Calling a non-`entry` internal function directly** in `test_scenario` instead of submitting the `entry` transaction the runtime would gate (#8/#14) — the L2 fidelity question: an internal function call skips the checks a real PTB (programmable transaction block) would run.
- **`test_scenario::take_shared` / `take_from_address` of an object the attacker couldn't access** in production (#1).
- **Funding the attacker with `Coin` minted for free** when the exploit needs real capital (#2).

A credible Sui L2 against a live runtime submits the transaction through a running network/driver and observes object state via RPC — not a direct internal-function call inside `test_scenario`.

## Severity / threshold

Direct theft or permanent freeze of owned/shared assets, or protocol insolvency → Critical. Loss to an identifiable subset with no special capability → High. Function/availability impact or conditional value leak → Medium. Use the anchors and thresholds in `solidity.md`.
