# Generic Code Review — Specialization Reference

## Review Targets

Targets are top-level source directories or modules. Ignore build outputs, vendor directories, caches, IDE configs, and the `.qa/` directory itself.

## What to Look For

Focus on bugs at **integration boundaries** — where modules connect. Surface-level single-file bugs are low value. The real bugs live in:

### Cross-Module Contracts
- Mismatched assumptions between caller and callee
- Module A passes data that Module B doesn't handle correctly
- Interfaces that promise one thing but deliver another
- Type mismatches that compile but break at runtime (runtime shapes vs compile-time types)

### Architectural Weak Points
- Data flows that lose information as they cross boundaries
- State shared without proper synchronization
- Error propagation that breaks the chain — an error swallowed in module A causes module B to operate on stale/wrong data

### Lifecycle and Ordering
- Initialization order dependencies
- Cleanup that doesn't happen
- Resources that leak across module boundaries
- Setup/teardown asymmetry

### Silent Failures
- Try/catch that swallows errors silently
- Default values that mask real problems
- Fallback paths that hide broken primary paths
- Logging without action

## What NOT to Report

- Code smells, style issues, missing types, cosmetic problems
- Theoretical bugs that require impossible preconditions
- Performance concerns (unless they cause incorrect behavior)
- Missing features or incomplete implementations (unless they cause data corruption)

## Lens overlay

Stack-neutral signals for the domain-agnostic lenses in `lenses/*.md`. The lens file owns the attack; this row names where it surfaces in any codebase.

| Lens | Generic signals |
|------|-----------------|
| access-control | auth middleware/guards, role checks, session/token validation, a check present on one route but missing on a sibling |
| arithmetic-precision | division before multiplication, numeric casts, float/decimal money math, unit/scale mismatches |
| state-invariant | accounting totals vs line items, paired fields updated together, post-condition checks, status-flag transitions |
| asymmetry | create/delete, add/remove, acquire/release, open/close, enqueue/dequeue pairs that must mirror |
| boundary | empty collection, zero/null input, max length/size, first/last element, off-by-one in indexing or ranges |
| economic | pricing/quote logic, fee/reward distribution, rate limits, resource accounting, ordering of value-affecting ops |
| execution-trace | callbacks/hooks, async interleaving and races, partial failure/rollback, retry idempotency, shared mutable state |
| periphery | external API/library calls, return-value/error handling, deserialization of untrusted data, dependency version drift |
| first-principles | comments asserting "can't happen"/"trusted", function names vs behavior, undocumented preconditions |

## Annotation Guidance

Use function-level annotations when you can name a concrete function. Use file-level annotations for files reviewed holistically. Always include the date and what was checked.
