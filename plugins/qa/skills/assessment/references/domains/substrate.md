# Domain Overlay — Substrate / FRAME Pallets

> Bug taxonomy adapted from Trail of Bits' "building-secure-contracts" substrate
> vulnerability guidance (https://github.com/trailofbits/skills), CC BY-SA 4.0.
> This adaptation is likewise offered under CC BY-SA 4.0.

The general-purpose core applies. This overlay adds the Substrate/FRAME-specific bug taxonomy, excluded-actor defaults, and fabrication tells unique to the runtime/dispatchable model. Re-use the Immunefi-style severity anchors and the High-vs-Medium "hand-wavy hypotheticals" hinge from `solidity.md`; only the bug classes and test primitives differ.

## What the runtime model already shapes

- Dispatchables run in a single-threaded, deterministic runtime — there is no EVM-style reentrancy via dynamic dispatch to attacker code mid-call. The execution-trace risk is partial writes on the error path, not reentrancy.
- Arithmetic does **not** abort by default: in release builds raw `+ - * /` wraps silently. So overflow is a live bug class here (unlike Move/Sui), and a finding that assumes a panic-on-overflow is a misread.
- A panic is not a safe abort — it halts block production and can crash nodes, so "it just panics" is an availability bug, not a non-issue.

## Recurring high-impact bug classes

- **Bad origin** — `ensure_signed` (or no check) where `ensure_root`/`ForceOrigin`/`AdminOrigin` is required; the core access-control bug. Also `pallet_sudo` left in a production runtime.
- **Unchecked arithmetic** — raw operators or truncating `as` casts on balance/supply/share math, enabling inflation or theft.
- **Panic DoS** — `unwrap`/`expect`/unchecked indexing/zero-division reachable from a dispatchable, halting the chain.
- **Weight/fee mismatch** — variable- or unbounded-cost logic with fixed/undersized weight → near-free spam DoS.
- **Verify-first-write-last violations** — storage mutated before validation, or missing `#[transactional]`, leaving corrupted state after a failed call.
- **Unsigned-tx validation gaps** — `validate_unsigned` with weak checks or no replay protection.
- **Weak randomness** — `collective_flip` or subject-less `random()` feeding a value-bearing outcome.

## Excluded-actor defaults (node 3)

Reject unless scope makes the actor untrusted: root / `sudo` / a council or `ForceOrigin` holder acting maliciously; an attacker needing a leaked admin key with no bug to obtain it; validator-level block reordering when out of scope; another pallet's or chain's failure the attacker doesn't cause.

## Fabrication tells — Substrate test harness

When a green result (`cargo test` with `mock`/`new_test_ext`, or `try-runtime`) hinges on these, map to the checklist:

- **Dispatching from `RuntimeOrigin::root()`** (or a forced/sudo origin) to authorize the "attack" — stands in for an origin the attacker cannot hold; the access-control analogue of pranking `admin`. A real attack dispatches from `RuntimeOrigin::signed(attacker)`.
- **Calling an internal `impl Pallet` helper directly** in the test instead of the `#[pallet::call]` dispatchable the runtime would gate — skips the origin/weight checks a real extrinsic runs.
- **Seeding state via `mock` genesis or direct `Storage::put`** that no extrinsic path produces, then "exploiting" it.
- **Funding the attacker for free** in the mock when the exploit needs real capital.
- **Asserting on a panic in the mock** as if it were a clean abort, without showing the same panic halts a real node.

A credible Substrate L2 against a live runtime submits the extrinsic through a running node / `try-runtime` against real state — not a direct internal-function call inside the mock.

## Severity / threshold

Balance/supply inflation, direct theft, permanent freeze, or chain-halting node-crash DoS → Critical/High per blast radius. Spam DoS from underweighted operations, or state corruption from write-before-verify reachable by an unprivileged signer → High/Medium. Conditional value leak, unsigned-tx spam, or weak randomness with limited leverage → Medium. Use the anchors and thresholds in `solidity.md`.
