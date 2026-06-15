# PoC Fabrication / Unrealism Checklist

This is the most important — and most domain-specific — gate. Run it **before** you commit to a severity. Each item answers one question: *"Is this PoC demonstrating a bug, or is the test rigged to manufacture one?"*

The governing principle: a test primitive (a mock, an impersonation, a seeded balance, a time warp) is **legitimate** when it stands in for a mechanism that really exists in production, and a **fabrication** when it short-circuits the very control whose presence is part of the security argument. So for every manipulation in the PoC, force the answer to: **"Which real production mechanism does this correspond to?"** No honest answer → fabrication.

When you flag an item, cite it by number **and** quote the exact PoC line. One unjustified fabrication that bypasses a control in the security argument makes the finding **invalid** (Phase 4).

> **False-positive warning.** Many legitimate PoCs use impersonation/mocks honestly — e.g. pranking an ordinary EOA to show a real public call, or mocking a clock. The test is not "does the PoC use cheatcodes," it is "does a cheatcode bypass a control that production would enforce." You must read the access-control modifiers and role-grant logic, not pattern-match on the cheatcode name. Smart-contract-specific tells live in `domains/solidity.md`; the items below are framed generally and apply to any language/framework (substitute the equivalent test-double, fixture, or harness primitive).

## A. State-seeding red flags — the attacker does not control this state in production

1. Writes directly to private/internal storage that has no public setter and is never set during normal operation (e.g. Foundry `vm.store`, or a test reaching into a private field).
2. Funds the attacker with assets/balance they never acquired through real actions, when the bug's economics depend on that free capital (e.g. `deal`/`vm.deal`, a fixture minting tokens for free).
3. Initializes state in setup to a configuration no legitimate deployment/init path could produce (e.g. an AMM pool with reserves its own invariant math would forbid).
4. Hardcodes oracle/price/external inputs to values that real circuit-breakers, bounds checks, or staleness checks would reject in production.
5. Skips initialization the real pipeline performs — constructor logic, role grants, parameter setting, migrations.

## B. Identity / authorization fabrications

6. Impersonates an owner/admin and uses an admin-only call to "set up" the attack — meaning the bug actually requires admin in the first place. (Internal protocol roles are trusted by default.)
7. Impersonates an address holding a privileged role (minter, pauser, governance, keeper) without showing how an *unprivileged* attacker obtains that role.
8. Calls a function directly from an EOA when production routes it through a router/proxy/middleware that applies validation the PoC skips.
9. Spoofs an inter-contract / inter-service call that the real calling component would never actually make.

## C. Dependency / external-call fabrications

10. Stubs an external dependency (oracle, token, DEX, API) to return a value the real one cannot — a feed returning a negative price, an ERC-20 `transfer` silently returning false, an HTTP 200 the real service never emits.
11. Replaces an audited library/module with a malicious stub when the real one is not pluggable.
12. Assumes integration with an input/token type the project explicitly excludes (rebasing, fee-on-transfer, reentrant-callback tokens; unsupported encodings) — auto-invalid unless the scope docs declare it supported.

## D. Sequence / ordering fabrications

13. Calls functions in an order the real code prevents (e.g. `withdraw` before `deposit` when deposit-first is enforced).
14. Re-enters a function whose real call-graph cannot reach it — read the dispatcher/router, not just the leaf.
15. Assumes atomic execution across steps that, in production, would have validator/miner/scheduler intervention between them.

## E. Economic / MEV fabrications

16. Assumes a sandwich/front-run is profitable without accounting for slippage tolerances, fees, and cost of capital.
17. Assumes the attacker can place transactions at arbitrary positions in a block on a chain with a private mempool or commit-reveal.
18. Uses zero/infinite gas (or ignores resource limits), when the real attack would exceed the block gas limit or be unprofitable.

## F. Test-rig red flags — the test proves less than it claims

19. Asserts the post-condition the attacker *wanted* but never verifies the protocol **invariant** is broken — the action-state differential is missing (see `execution-protocol.md`).
20. "Passes" only because an assertion checks against a value the test itself wrote moments earlier (tautological assertion).
21. The PoC actually reverts/errors but is presented as success — an "expected revert" with no precise selector/error match showing the revert is the *intended* one.
22. The test mutates the source under test (adds helpers, exposes internals, comments out a check) — the bug must reproduce against the **original** code/bytecode.

## Recording the audit

In the Investigation section, give a per-item line only for items you triggered (cite line + the missing production mechanism), and a one-line "no other fabrications found" for the rest. If you justified a manipulation, say which production mechanism it stands in for — that record is what lets a human re-check your leniency as well as your strictness.
