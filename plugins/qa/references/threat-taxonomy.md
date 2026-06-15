# Threat-Model Taxonomy (domain-agnostic)

## Usage contract — read before you use this file

This is an **IDENTIFICATION library, not a prose template.** Use it to ask the right questions per system archetype, then translate the answers into concrete review targets **in your own words**.

- DO: classify the system along the three axes below, then emit targets naming the specific behavior to check.
- DO NOT: paste any wording from this file — field labels, attack-pattern phrases, "→ attacker drains X" strings — into `.qa/targets.md` or issue files.

✅ Target: *"First depositor mints shares against an empty pool — verify the share-price math resists the donation/inflation attack."*
❌ Target: *"VALUE-CUSTODY THREAT: first-depositor inflation → attacker donates → victim rounds to zero."* (teaching prose, not a target)

Classify along **all three** axes — they are orthogonal. A bridge endpoint is a value-custody component (axis 1), in steady-state and upgrade phases (axis 2), exposed to a temporal/cross-chain dependency (axis 3). Each match is a candidate target.

Each entry uses the uniform 5-field schema: **Detection signals → Ranked adversaries → Attack patterns → Critical invariants → Look first.** Future stacks instantiate the same schema in `specializations/<stack>/threats.md`.

## Axis 1 — Component / trust-boundary type

### Value-custody (holds or moves assets)
- **Detection signals** — balances, deposits, transfers, mint/burn, payout, escrow.
- **Ranked adversaries** — external profit-seeker > griefer > careless privileged actor.
- **Attack patterns** — accounting asymmetry, rounding leak, double-spend, drain via reentrancy/ordering.
- **Critical invariants** — value conserved; sum of parts == total; no path mints value from nothing.
- **Look first** — the withdraw/redeem path and every place a balance is written.

### Access-control / privilege boundary
- **Detection signals** — auth checks, roles, owner/admin, capability tokens, signature/nonce checks.
- **Ranked adversaries** — unprivileged escalator > lower-privileged role > outsider.
- **Attack patterns** — missing check, check after effect, escalation via init, forged caller, sibling fn unguarded.
- **Critical invariants** — every state-changing path authorizes before acting; roles cannot self-escalate.
- **Look first** — initializers, role grants, and any function family where one member guards and another doesn't.

### External-interface boundary (untrusted input enters)
- **Detection signals** — public entry points, request handlers, message/event consumers, decoders.
- **Ranked adversaries** — crafted-input attacker > replayer > spammer.
- **Attack patterns** — unvalidated input, type/shape confusion, replay, injection into a trusted sink.
- **Critical invariants** — input validated before use; one request cannot act as another; no trust inferred from shape.
- **Look first** — the first function each external actor can reach, before any guard runs.

### Pricing / valuation component
- **Detection signals** — price/quote reads, oracles, rate/ratio math, TWAP, liquidity-derived values.
- **Ranked adversaries** — flash-loan manipulator > stale-data exploiter > MEV ordering.
- **Attack patterns** — spot-price manipulation, stale/single source, manipulable mid-trade, rounding in rate math.
- **Critical invariants** — price source is manipulation-resistant and fresh; decisions use a value an attacker can't move cheaply.
- **Look first** — every consumer of a price and what it does if the price is wrong.

## Axis 2 — Lifecycle phase

### Init / deploy
- **Detection signals** — constructors, `initialize`, one-time setup, genesis/seed config.
- **Ranked adversaries** — front-runner of init > re-initializer > misconfigurer.
- **Attack patterns** — uninitialized state used, init callable twice, front-run first-use, zero/default admin.
- **Critical invariants** — init runs exactly once, atomically, before any use; no privileged slot left default.
- **Look first** — what holds between deploy and first legitimate call.

### Steady-state
- **Detection signals** — the normal user flows; the bulk of state mutations.
- **Ranked adversaries** — external profit-seeker > griefer.
- **Attack patterns** — the axis-1 patterns under live concurrency and adversarial sequencing.
- **Critical invariants** — per-operation invariants hold on every path including error paths.
- **Look first** — the highest-value steady-state flow and its error/partial-failure branch.

### Upgrade / migration
- **Detection signals** — upgrade hooks, version bumps, storage migrations, proxy patterns, data re-shaping.
- **Ranked adversaries** — upgrade-authority abuser > migration-gap exploiter.
- **Attack patterns** — storage layout drift, state un-migrated, new code breaks old invariant, upgrade reachable by wrong actor.
- **Critical invariants** — state survives the upgrade intact; old invariants still hold under new code; upgrade is authorized.
- **Look first** — what assumptions the new version makes about state the old version wrote.

### Shutdown / emergency
- **Detection signals** — pause, halt, emergency-withdraw, kill switch, circuit breaker.
- **Ranked adversaries** — pause-griefer > escape-hatch abuser.
- **Attack patterns** — pause weaponized to freeze funds, emergency path skips checks, asymmetric pause/unpause.
- **Critical invariants** — emergency mechanisms can't be turned into the attack; users can always exit honestly.
- **Look first** — who can trigger the emergency path and what checks it bypasses.

## Axis 3 — Dependency layer

### Direct dependency (called code you don't own)
- **Detection signals** — external/library/inherited calls, integrations, callbacks, adapters.
- **Ranked adversaries** — malicious/compromised dependency > unexpected-return exploiter.
- **Attack patterns** — unchecked return, unhandled failure mode, callback re-entry, dependency lies or reverts.
- **Critical invariants** — every dependency result is validated; failure is handled; control returning from a callee can't corrupt state.
- **Look first** — the seam where in-scope code consumes an out-of-scope result.

### Shared state (multiple components/actors touch the same data)
- **Detection signals** — global/shared storage, common accounts, pooled balances, shared registries.
- **Ranked adversaries** — concurrent-writer > state-desync exploiter.
- **Attack patterns** — race/interleave, one writer desyncs a paired field, stale read across components.
- **Critical invariants** — shared state stays consistent under concurrent and interleaved access.
- **Look first** — two paths that write the same state and whether either assumes exclusivity.

### Temporal (time, ordering, or external timing)
- **Detection signals** — timestamps, deadlines, epochs, block/slot numbers, windows, snapshots.
- **Ranked adversaries** — ordering manipulator > boundary-timing exploiter.
- **Attack patterns** — front/back-run, boundary-second qualifies for wrong window, snapshot gamed, deadline too loose.
- **Critical invariants** — outcomes don't depend on attacker-controllable ordering; time boundaries are unambiguous.
- **Look first** — every decision that reads time or assumes an order of operations.
