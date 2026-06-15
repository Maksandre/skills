# Domain Overlay — Solidity / EVM Smart Contracts

The general-purpose core applies. This overlay adds the EVM-specific bug taxonomy, the hard-coded invalid-finding rules, the excluded-actor defaults, and the Foundry cheatcode detectors that map onto the fabrication checklist. Treat the rule lists as **defaults the project's scope docs (README / contest page) can widen or narrow** — read the program policy first and let it override.

If this is an Immunefi-style bounty triage, default to **Immunefi v2.3 severity exactly** (payouts are pegged to it, not to CVSS). If it is an in-house review without bounty exposure, weight CVSS v4.0 and impact reasoning together.

## Recurring high-impact bug classes

Reentrancy (single-function, cross-function, cross-contract, read-only, cross-chain — all one root cause) · access control / missing-modifier / wrong-role · integer overflow/underflow (in `unchecked` and pre-0.8) · oracle manipulation (spot-price, stale price, missing min/maxAnswer) · accounting/logic errors (share inflation, rounding, ERC-4626 donation/inflation) · slippage / sandwich / MEV · front-running incl. initializer front-run (valid only if it causes irreversible damage) · signature replay (cross-chain, missing nonce, EIP-712 domain confusion) · upgradeability / storage-layout collisions · flash-loan-amplified attacks (downgrade one level when the protocol is sound in isolation).

## Invalid-finding rules (hard, override-able by scope)

These are **not** valid Medium/High by default (Sherlock's enumerated invalid categories, condensed). When a finding matches one and the scope docs do not explicitly elevate it → `challenged` (or cap at Low):

1. Gas optimizations (judged separately, never here).
2. Missing zero-address checks.
3. Generic user-input validation with no demonstrated impact.
4. Admin/owner misconfiguration or admin acting maliciously (internal roles are trusted by default).
5. Accidental token transfers to a contract / loss from user error.
6. Loss of airdrops or external rewards not part of the protocol's accounting.
7. Chain re-orgs.
8. Sequencer downtime on L2s.
9. "Future issues" — bugs that only arise from a hypothetical later code change.
10. Non-standard tokens (rebasing, fee-on-transfer, ERC-777 callbacks, >18 decimals, blacklist) **not declared supported** in the README. (If the PoC assumes one of these and the README is silent → checklist item 12, invalid.)
11. Issues from a previous contest/audit marked `won't fix`, or a prior audit marked `acknowledged (not fixed)` → `known`, not new.
12. Front-running on a private-mempool chain (and see the downgrade rule).
13. DoS lasting under a week with no time-sensitive function affected.
14. Theoretical impact with no PoC.

## Excluded-actor defaults (node 3 of the decision tree)

Reject unless scope makes the actor untrusted:

- A trusted admin / owner / multisig / governance / keeper acting maliciously.
- An attacker who must control a leaked key or a privileged address, with no additional bug to obtain that privilege.
- An attack that needs another protocol's failure the attacker does not cause (e.g. a stablecoin depeg the attacker doesn't trigger).
- 51% attacks; attacks requiring capital exceeding available supply (Immunefi's "$1 billion" feasibility limit).

## Severity anchors (Immunefi v2.3)

- **Critical** — direct theft of any user funds; permanent freezing of funds; protocol insolvency; manipulation of governance voting result.
- **High** — assets stolen/lost/compromised directly, or indirectly via a valid attack path **without hand-wavy hypotheticals**; an affected party loses >1% **and** >$10 of principal/yield.
- **Medium** — assets not at direct risk but protocol function/availability impacted, or value leaks via a path **with stated assumptions but external requirements**; loss >0.01% **and** >$10, or core functionality breaks.
- **Low / QA** — state-handling quirks, spec deviations with no asset risk, off-chain monitoring gaps.

**The High-vs-Medium hinge** is Code4rena's "hand-wavy hypotheticals" test: enumerate every assumption the indirect attack path needs and demand each be justified by a documented protocol state or a real actor capability. A direct path with no external requirement → High. A path that works only "if the market does X and a keeper does Y and a third protocol does Z" → Medium at best. This test is irreducibly judgment-bound — you cannot fully automate it; the most you can do is list the assumptions and refuse to credit the ones nothing supports.

## Foundry cheatcode → fabrication-checklist mapping

When you audit the PoC (Phase 3 / execution-protocol §4), annotate every cheatcode. Read the access-control modifiers and role-grant logic — **do not pattern-match on the cheatcode name**; the same primitive is legitimate or fabricated depending on what control it bypasses.

| Cheatcode | Legitimate use | Fabrication tell (checklist #) |
|---|---|---|
| `vm.prank` / `vm.startPrank` | Show a real public call from an arbitrary EOA. | Impersonating `owner`/`admin`/a role the attacker can't obtain to "set up" or perform the attack (#6, #7). |
| `vm.store` | (rare) reproduce a state a real tx sequence reaches. | Writing a private slot with no public setter, never set in normal operation (#1). |
| `vm.load` | Read state to assert on it. | Used to *derive* a value the attacker couldn't observe on-chain, then fed back as if known. |
| `deal` / `vm.deal` / `hoax` | Fund a test actor when capital isn't the exploit's crux. | Giving the attacker free tokens/ETH when the bug's economics depend on that capital (#2). |
| `vm.mockCall` / `vm.mockCallRevert` | Stub an out-of-scope dependency unrelated to the bug. | Forcing an oracle/token/DEX to return a value the real one cannot (negative price, silent-false `transfer`) — stubbing the exact dependency whose real behavior would stop the bug (#10). |
| `vm.etch` | Deploy a needed helper. | Replacing an audited, non-pluggable library/contract with a malicious stub (#11). |
| `vm.warp` / `vm.roll` | Advance time/blocks the protocol genuinely allows. | Skipping a time-lock / vesting / cooldown that is itself the control under test (#15). |

Also flag: an "expected revert" presented as success without `vm.expectRevert(<selector>)` proving the revert is the intended one (#21); and any test that adds helpers to or exposes internals of the contract under test rather than reproducing against the original (#22).

## Already-deployed check

If the contracts are live, the known-issue search includes: deployed bytecode hash vs. the audited commit on the block explorer, and proxy/implementation upgrade history since the audit. A bug already fixed in the deployed implementation (but present at the audited commit) is `known`.
