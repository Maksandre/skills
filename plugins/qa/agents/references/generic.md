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

## Annotation Guidance

Use function-level annotations when you can name a concrete function. Use file-level annotations for files reviewed holistically. Always include the date and what was checked.
