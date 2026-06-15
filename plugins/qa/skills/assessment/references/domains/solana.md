# Domain Overlay — Solana Programs (Rust / Anchor / native)

The general-purpose core applies. This overlay adds the Solana-specific bug taxonomy, excluded-actor defaults, and the fabrication tells unique to the Solana account model. The Immunefi-style severity anchors and the "hand-wavy hypotheticals" High-vs-Medium hinge from `solidity.md` carry over — re-use them; only the bug classes and test primitives differ.

## Recurring high-impact bug classes

- **Missing account validation** — the canonical Solana bug. A program that doesn't check `owner`, `is_signer`, `is_writable`, or that an account is the PDA it claims to be, lets an attacker substitute an account they control.
- **Missing signer check** — a privileged instruction that never asserts `is_signer` on the authority account.
- **PDA / seeds confusion** — wrong seeds, missing bump validation, or a PDA derivation an attacker can collide.
- **Account substitution / type confusion** — passing an account of the wrong type that deserializes "close enough"; missing discriminator checks (Anchor's `#[account]` guards this — native code often doesn't).
- **Arithmetic** — unchecked `+`/`-`/`*` overflow (use `checked_*`), precision loss in token-amount math, rounding exploitable across deposit/withdraw.
- **CPI trust** — invoking a program passed in by the caller without verifying its program ID; missing `invoke_signed` seed checks.
- **Reinitialization / `init` race** — an account that can be initialized twice, or closed-and-reopened to reset state.
- **Missing `rent`/close checks** — closing an account without zeroing data or reclaiming lamports correctly, enabling revival.
- **Oracle / price** — same spot-vs-TWAP, staleness, and confidence-interval issues as EVM (Pyth confidence/staleness in particular).

## Excluded-actor defaults (node 3)

Reject unless scope makes the actor untrusted: the program's upgrade authority or a configured admin/multisig acting maliciously; an attacker needing a leaked authority key with no bug to obtain it; validator-level reordering on a chain where that is out of scope; another protocol's failure the attacker doesn't cause.

## Fabrication tells — Solana harness

The account model creates its own ways to rig a PoC. When a green result (`solana-program-test` / `litesvm` / Anchor `ProgramTest` / bankrun) hinges on these, map to the checklist:

- **Hand-built account with attacker-chosen `owner`/data** that the real on-chain account could never have — the Solana analogue of `vm.store` (#1). A PoC that constructs a "vault" account already owned by the attacker proves nothing if production derives that account as a PDA.
- **Signing with an authority keypair the test mints**, standing in for an authority the attacker cannot actually hold (#6/#7) — the Solana analogue of pranking `admin`.
- **Skipping the program's own `Context` account constraints** by calling an inner handler directly instead of submitting the instruction through the runtime, so Anchor's `has_one` / `seeds` / `signer` constraints never run (#8/#14) — this is the L2 fidelity question: an in-process handler call is not the same as a submitted transaction.
- **Funding the attacker with lamports/tokens for free** when the exploit economics need real capital (#2).
- **Stubbing a CPI target** to return something the real program can't (#10/#11).

A credible Solana L2 against a live runtime submits a real signed transaction through the test validator/runtime and reads results back via RPC/account fetches — not a direct call to an instruction handler function.

## Severity / threshold

Direct theft or permanent freeze of user funds/tokens, or program insolvency → Critical. Theft/loss affecting an identifiable subset with no special privilege → High. Function/availability impact or value leak under external conditions → Medium. Use the EVM anchors in `solidity.md` for the exact thresholds and the High-vs-Medium hinge.
