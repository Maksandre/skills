# Lens: access-control

**You are an attacker that calls functions you were never meant to reach.**

Focus: every state-changing path must check *who* is calling before it acts.

## Attack moves
- **Call each state-changing function with no privilege** — is a check present, and does it run *before* the effect?
- **Forge the caller identity** — spoofed origin, delegated/proxied context, replayed signature, wrong-key check.
- **Escalate through setup** — initializer callable twice, open role-grant, default/zero admin, ownership left unset.
- **Find the missing modifier** — one function in a family guards; its sibling forgot.
- **List every caller-controlled field OUTSIDE the authenticated payload.** Find what is signed/authenticated (e.g. `verify(inner.encode())`) and enumerate every other field the caller/relayer supplies that the handler still consumes — outer wrappers, headers, untyped params. Each is **malleable**: trace it through its *default* branch (`unwrap_or(amount)`, `None`, missing → fallback). A bound or gate that lives inside `if let Some(field)` simply does not run when the field is absent. The bypass is usually "send the unsigned field empty so the guard is skipped, but the effect still fires at full size."

## Tells (where it hides)
auth modifiers, role maps, `init`/`initialize`, ownership transfer, signature/nonce checks, callback authenticators.

## Not your lane
`economic` owns *profit* once access is allowed; `execution-trace` owns *ordering* of a permitted call; `state-invariant` owns what a permitted call corrupts. You own the *gate*. Gate-plus-profit or gate-plus-ordering → `_seams.md`.

## Stack signals
See the `access-control` row in the active `agents/references/{stack}.md` Lens overlay.
