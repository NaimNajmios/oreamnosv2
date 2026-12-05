# Module contracts

The seven contracts that bind the modules. Each row says whether the contract is **machine-verified** (a test fails when it breaks) or **convention only** (documented intent). Update this table when a contract changes; the ADRs in `docs/adr/` explain the decisions behind them.

| # | Contract | Owner / implementation | Evidence | Status |
|---|----------|------------------------|----------|--------|
| 1 | **Typed failure** — `DioException → ErrorMappingInterceptor → Failure → Result<T>.fold` | `lib/core/error/failures.dart`, `lib/core/network/interceptors/error_interceptor.dart`, repository interfaces in `lib/core/repositories/` | `test/unit/interceptors_test.dart` (429 → `RateLimitFailure`, 402 → `PaymentRequiredFailure`), `test/unit/rate_limit_flow_test.dart`, ADR-001 | Machine-verified at network/repository boundary and at the exception boundary (`exception_mapper.dart`) |
| 2 | **Null discipline** — "null means unavailable, never zero" | `lib/domain/models/facebook_page_insights.dart`, `lib/domain/services/home_widget_snapshot_builder.dart` | `test/unit/home_widget_snapshot_test.dart:915,925`; `test/unit/facebook_page_insights_service_test.dart` | Machine-verified |
| 3 | **Partial failure** — one rejected metric does not fail the whole request | `_merge` + `failures` in `lib/data/services/facebook_page_insights_service.dart` | `test/unit/facebook_page_insights_service_test.dart:238` ("one rejected metric returns partial data instead of failing") | Machine-verified |
| 4 | **Research surfacing** — search failures are shown, not swallowed | `lib/domain/services/enrich_context_usecase.dart` (via `ISearchRepository`) | `test/unit/enrich_context_usecase_test.dart:108` | Machine-verified |
| 5 | **Handoff** — generated content flows Generate/Cards → Publish without auto-posting | `lib/ui/features/publish/view_models/publish_handoff_view_model.dart` | `lib/ui/features/shell/views/modern_app_shell.dart:47`, `publish_hub_screen.dart`, `facebook_compose_screen.dart:495` | Convention + widget coverage |
| 6 | **Stage merge** — first non-null metadata wins so a failed stage's data is not discarded | `StructuredMetadata.merge` in `lib/data/services/extraction/extraction_models.dart`, `fallback_ladder.dart` | `test/unit/extraction/` (ladder + metadata tests) | Machine-verified |
| 7 | **Quality gate** — shared interstitial/link-density scoring for every extraction path | `lib/data/services/extraction/quality_scorer.dart` | `test/unit/extraction/quality_scorer_test.dart` and ladder/adapter tests | Machine-verified |

## Domain normalization contracts

- `FootballOcrParser.formatForPrompt` normalizes scorelines before they reach prompts (OCR → LLM).
- `PerformanceDeltas` (ADR-003) is the single raw delta computation used by the Publish Performance screen and the home-widget snapshot builder; consumers choose their own presentation.

## Cross-cutting services

`UsageService`, `LogService`, `FacebookDiagnostics` and the `lib/config/theme/` tokens are shared by every module through `get_it` / Riverpod. Design tokens are declared the source of truth in `docs/design-system-threads.md`.

## Verification rule

`supporting_mdskill/` process docs require requirement-to-implementation verification in both directions (UI without backend, backend without UI). That is a process, not an automated gate: run the named test in the table above, then inspect the consumer and producer sides of the contract manually before declaring it intact.
