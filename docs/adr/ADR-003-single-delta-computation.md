# ADR-003: One pure source of truth for metric deltas

**Date:** 2026-12-05
**Status:** Accepted
**Project / Scope:** `domain/services`, Publish performance UI, home-screen widget payload

---

## Context

The Publish hub computes deltas with `computePerformanceDeltas` in `facebook_performance_view_model.dart:250` (labelled `FacebookMetricDelta` list using `compactMetric`). `HomeWidgetSnapshotBuilder._pageMetrics` (`:153-182`) independently computes signed compact strings with private `_signedCompact`/`_compact`. Both preserve null discipline ("missing previous window omits deltas"), which is why tests stayed green, but the *math and formatting are duplicated*. Drift would make the widget disagree with the app screen.

## Decision Drivers

- The null/partial-data contract is the best-enforced contract in the repo; delta formatting must not undermine it.
- Kotlin widget code parses delta strings from the payload — formatting changes are user-visible.
- Business math belongs in `domain`, not in a ViewModel or a widget builder.

## Options Considered

### Option 1: Keep two implementations *(status quo)*
**Pros:** none beyond zero work. **Cons:** drift risk; duplicate tests. **Fit:** Low.

### Option 2: Shared pure domain function, consumer-specific presentation *(chosen)*
**Pros:** one computation and one formatter; UI keeps its labels; widget keeps its `String?` payload. **Cons:** new domain file and test. **Fit:** High.

### Option 3: Make the widget call the UI ViewModel
**Pros:** no new file. **Cons:** domain → UI import inversion; widget snapshot builder must stay pure. **Fit:** Low.

## Decision

**Chosen option: Option 2.** `lib/domain/services/performance_deltas.dart` owns `MetricDelta`, `PerformanceDeltas.views/engagements` and `compactMetric`. `computePerformanceDeltas` delegates to it and adds labels; `HomeWidgetSnapshotBuilder` delegates to it and calls `compactSigned()`. Serialized widget strings must remain byte-identical.

## Consequences

### Positive
- Null discipline and formatting are defined once and tested once.
- `docs/contracts.md` can point to one implementation for the delta contract.

### Negative / Trade-offs Accepted
- A deprecated `compactMetric` alias remains temporarily in the ViewModel for test compatibility.
- Domain now owns a presentation-adjacent formatter; justified because two consumers need identical strings.

### Neutral / Follow-up Work
- `test/unit/performance_deltas_test.dart` covers null/zero/±small/±1.2k/±1.2m.

### Risks & Mitigations

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| Widget payload string changes | Medium | Run `home_widget_snapshot_test.dart` unchanged; compare one fixture byte-for-byte |
| UI label order changes | Low | Keep `computePerformanceDeltas` label mapping untouched |

## Revisit Conditions

Revisit if the widget adds delta types that the Performance screen does not show, or if formatting requirements diverge (then split formatters but keep the raw `MetricDelta` shared).

## References

- `lib/domain/services/home_widget_snapshot_builder.dart`
- `lib/ui/features/publish/view_models/facebook_performance_view_model.dart`
- `test/unit/home_widget_snapshot_test.dart`
