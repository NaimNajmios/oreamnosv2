# ADR-001: Typed Result boundary for module errors

**Date:** 2026-12-05
**Status:** Accepted
**Project / Scope:** cross-module error flow (`core`, `data`, `ui/features`)

---

## Context

`lib/core/error/failures.dart` defines `sealed Result<T> { Success | Error }`, `fold`, and seven `Failure` variants. Network errors are mapped by `ErrorMappingInterceptor`, and `IContentRepository`, `ICardRepository` and `ISearchRepository` already return `Result<T>`. `GenerateViewModel` folds typed `RateLimitFailure`/`PaymentRequiredFailure` at `generate_view_model.dart:1052-1175`.

However, the outer `catch (e, st)` of `GenerateViewModel` (`:1248`) still classifies errors with `e.toString()`, a `'Exception:'` prefix trim, and a special case for `TwitterExtractionException`. An earlier audit (based on stale docs) described the whole `Result` machinery as dead code, which obscured the real remaining gap: **some boundaries are typed, the exception boundary is not.** Stringly-typed classification makes fallback and retry behaviour depend on message text.

## Decision Drivers

- Rate-limit fallback must be driven by failure *type*, not message substrings.
- Share retries must distinguish transient network/source failures from permanent ones.
- A reviewer must be able to tell from `docs/contracts.md` which errors are typed and which are local.
- Keep user-facing messages unchanged during the migration.

## Options Considered

### Option 1: Keep string matching in ViewModels *(status quo)*
**Pros:** zero work. **Cons:** message wording changes silently break retry/fallback; not testable by type. **Fit:** Low.

### Option 2: Return `Result<T>` from every boundary and fold everywhere *(chosen)*
**Pros:** one failure taxonomy; tests assert types; message text becomes presentation-only. **Cons:** need a mapper for legacy exceptions thrown before repository calls. **Fit:** High.

### Option 3: Replace `Result<T>` with a single exception hierarchy
**Pros:** familiar to Dart developers. **Cons:** discards the already-working typed repository contract and `fold` tests. **Fit:** Low.

## Decision

**Chosen option: Option 2.** All errors crossing a module boundary are `Failure` variants carried by `Result<T>` or produced by a single pure mapper (`lib/core/error/exception_mapper.dart`). ViewModels must not classify errors with `toString()` or substring checks. Domain exceptions that carry feature-specific state (e.g. `FacebookApiException.needsReconnect`) remain local to their feature and are mapped at that feature's own boundary.

## Consequences

### Positive
- Rate-limit/payment/fallback decisions are type-driven and covered by `rate_limit_flow_test.dart`.
- One place (`exception_mapper.dart`) is allowed to stringify an unknown exception.
- `docs/contracts.md` can mark the typed-failure contract as enforced.

### Negative / Trade-offs Accepted
- A small mapper layer is added; unknown exceptions still become `UnknownFailure(e.toString())` as a last resort.
- `SourceContentFailure` adds a `url` field to the shared `Failure` hierarchy.

### Neutral / Follow-up Work
- `interceptors_test.dart` gains a `fold`-based assertion.
- `docs/roadmap/result.md` is marked historical; this ADR is the current record.

### Risks & Mitigations

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| Rate-limit fallback state machine changes | Medium | Change only error representation; run rate-limit/share-retry/background test suites |
| Import cycle from `core` to domain exceptions | Low | Move mapper to `domain/services` if needed; keep `Result`/`Failure` in `core` |

## Revisit Conditions

Revisit if a new provider or network path introduces a failure kind not representable by the seven `Failure` variants, or if `fold` usage drops below all repository boundaries in an audit.

## References

- `lib/core/error/failures.dart`
- `docs/roadmap/result.md` (historical)
- `docs/contracts.md`
