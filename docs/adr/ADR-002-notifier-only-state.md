# ADR-002: Notifier-only state management

**Date:** 2026-12-05
**Status:** Accepted
**Project / Scope:** `lib/ui/features/**/view_models`, screen-scoped controllers

---

## Context

`docs/roadmap/riverpod.md` records a hybrid state: `ChangeNotifierProvider`, `getIt`-backed ViewModels and `provider: ^6.1.4`. That state no longer exists — all five named ViewModels are `NotifierProvider`, `provider:` is absent from `pubspec.yaml`, and the app root is `ProviderScope`. One leftover remains: `FacebookCommentsController extends ChangeNotifier`, manually constructed in `facebook_comments_screen.dart` and disposed by hand. Mixed conventions make inter-module communication style inconsistent and force tests to use two patterns.

## Decision Drivers

- Uniform provider surface so `ref.watch(...select(...))` works everywhere.
- Screen-scoped state must still be disposed when the screen leaves.
- Tests should use `ProviderContainer(overrides: [...])` consistently.

## Options Considered

### Option 1: Leave the last ChangeNotifier *(status quo)*
**Pros:** no work. **Cons:** permanent hybrid; two test patterns; no `select` for comments. **Fit:** Low.

### Option 2: Convert to `NotifierProvider.autoDispose.family` keyed by postId *(chosen)*
**Pros:** matches current screen-scoped lifetime, uniform Riverpod API, testable via overrides. **Cons:** need to move `postId` into provider args and update tests. **Fit:** High.

### Option 3: Convert to a plain `StateProvider.family`
**Pros:** simplest. **Cons:** all mutation logic would move into the screen; loses the tested controller API. **Fit:** Low.

## Decision

**Chosen option: Option 2.** Every state container in `lib/` is a Riverpod `Notifier`. The comments controller becomes `FacebookCommentsNotifier extends Notifier<FacebookCommentsState>` exposed as `NotifierProvider.autoDispose.family<..., String>` keyed by `postId`. `ChangeNotifier` and the `provider` package are not used.

## Consequences

### Positive
- `grep -R 'extends ChangeNotifier' lib` returns nothing.
- Comments screen reads `ref.watch(facebookCommentsProvider(postId))` like every other feature.
- All tests use `ProviderContainer` overrides.

### Negative / Trade-offs Accepted
- `autoDispose` drops cached comments when the screen closes, matching today's manual `dispose`.
- Existing controller tests must be rewritten around a container.

### Neutral / Follow-up Work
- `docs/roadmap/riverpod.md` is marked historical.
- Enable `riverpod_lint` only when the pinned analyzer version allows it (deferred).

### Risks & Mitigations

| Risk | Likelihood | Mitigation |
|------|-----------|------------|
| State lost mid-test due to autoDispose | Medium | Keep a container reference alive in each test; add a listener before actions |
| Comments screen behavior changes | Low | Preserve `load()` on first entry and all action return values |

## Revisit Conditions

Revisit if a feature genuinely needs a controller that outlives its screen (then use a non-autoDispose provider and document why).

## References

- `lib/ui/features/facebook/view_models/facebook_comments_view_model.dart`
- `docs/roadmap/riverpod.md` (historical)
