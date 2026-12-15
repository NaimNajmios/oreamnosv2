# Architecture — Oreamnos

> Single-package Flutter app `pubspec.yaml:1` `project_type: app` · Dart `^3.13.1` · Flutter `3.47.1` stable · `flutter_riverpod 2.6.1` + `get_it`/`injectable 3.0.0` · `dio 5.11.0`

## Entrypoints

```
lib/main.dart:55 → configureDependencies() → NotificationService.init() → runApp(ProviderScope → OreamnosApp)
                                      ↳ font preflight: debug-only, unawaited
                                      ↳ QuickSettingsService.init(): unawaited after first frame
```

* `lib/main.dart:26` `runApp(const ProviderScope(child: OreamnosApp()))` — Riverpod root. DI via `lib/core/di/injection.dart:13` `getIt.init()` generated in `lib/core/di/injection.config.dart:28`.
* `lib/core/di/register_module.dart:10` provides `SharedPreferences` (async factory) + `FlutterSecureStorage(encryptedSharedPreferences:true)`.
* `lib/app.dart:17` `OreamnosApp extends ConsumerStatefulWidget` — `DynamicColorBuilder:80` (themes follow system `ColorScheme`), `ref.watch(settingsViewModelProvider)` for `themeMode`, `ShareIntentService` bottom sheet `app.dart:54`.

## Layers

```
lib/
├── config/           # Routes + theme
│   ├── routes/app_router.dart:16  RoutePaths + rootNavigatorKey + GoRouter
│   └── theme/         AppTheme/AppColors/AppSpacing/AppTypography/AppMotion
├── core/
│   ├── di/            injection.dart / injection.config.dart / register_module.dart
│   ├── error/         failures.dart  sealed Result<T>/Failure (active via IContentRepository)
│   ├── network/       ApiClient pooled Dio + 4 interceptors Auth→Retry→ErrorMapping→Logging
│   └── repositories/  IContentRepository / ICardRepository / IUsageRepository / ISettingsRepository
├── data/
│   ├── models/        AiProvider (4) — baseUrl + nextFallback chain
│   └── services/      Curators (Gemini/OpenAICompat + TokenUsageSideChannel), CardDataExtractor,
│                      WebScraperService/ProviderApiService (dio), PreferencesService, UsageService,
│                      LogService, ExportService, ColorExtractor, MLKitVisionExtractor (on-device OCR fallback)
├── domain/
│   ├── models/        CardData 13 Freezed (12 templates + SparseCard), CardTemplate 13, CardConfig 26 (10 ImagePos,5 ExportSize,5 Filter),
│   │                  CuratedPost, UsageLog, AppThemeMode 9, CardConfigSnapshot
│   └── services/      IContentCurator, CardPromptManager (registry-driven), GenerationPromptManager (jsonSchema strict),
│                      TokenUsageSideChannel, JsonCleaner, FootballOcrParser
└── ui/
    ├── core/          AppCard/AppButton/AppChip/AppInput + SkeletonLoader (minimal) / _WatermarkOverlay drag + SuccessOverlay 25p + RateLimitDialog
    └── features/      generate (Notifier<GenerateUiState>) / card_generator (Notifier<CardGeneratorState>, 13 renderers, Freeform drag, PicsartToolDock 6 panels) / publish + facebook / settings / usage / shell
```

### Boundaries

* **UI → ViewModel(Notifier) → Repository(Result) → Curator/ApiClient** is the enforced direction. `GenerateViewModel` now `ref.read(contentRepositoryProvider).generateStructuredPost(..., cancelToken:).timeout(AppConstants.generationReceiveTimeout 90s)` `lib/ui/features/generate/view_models/generate_view_model.dart` → `Result.fold` typed `RateLimitFailure/AuthFailure`; `CardGeneratorViewModel` via `ref.read(cardRepositoryProvider)` `card_generator_view_model.dart:142` + `IContentRepository.rewriteField` `455`.
* Domain owns Freezed models (`CardData 13` `lib/domain/models/card_data.dart:68` `sealed class CardData`) and service interfaces (`IContentCurator:1`, `TokenUsageSideChannel`).

### Background generation

An in-flight AI generation must survive a minimized app. Dart keeps running
after Home-press, but Android treats that process as cached: it can be frozen
(Android 12+) or reaped by the low-memory killer, stalling the request, Dio's
90s receive window and the VM's 150s watchdog. The fix is a **foreground
service**, owned by `lib/data/services/background_generation_guard.dart`:

```
GenerateViewModel.isGenerating: false → true   (app.dart ref.listenManual)
    → BackgroundGenerationGuard.begin()
    → NotificationService.startGenerationProgress()
    → AndroidFlutterLocalNotificationsPlugin.startForegroundService(
        id 1002, dataSync, startNotSticky, silent ongoing channel)

... any terminal state (success/error/rate limit/cancel/reset/watchdog) ...
    → isGenerating: true → false
    → BackgroundGenerationGuard.end() → stopForegroundService()
```

* The service is started in `app.dart:initState` while the app is still
  visible; Android 12+ forbids a background start. Starting on the status
  transition (rather than in the view model) covers all terminal paths with
  one edge.
* `ForegroundService` is declared in `AndroidManifest.xml` with
  `foregroundServiceType="dataSync"`, `stopWithTask="true"` and the matching
  `FOREGROUND_SERVICE(_DATA_SYNC)` permissions. `stopWithTask` avoids a zombie
  "Generating…" row after Recents removal; Home-press does not remove a task.
* `startNotSticky` avoids a null-intent restart, which the plugin's
  `ForegroundService` does not guard against. The row uses a dedicated
  low-importance channel so "Post Ready" stays high-importance.
* Rejected/unsupported starts degrade to no keep-alive; the generation itself
  never aborts. Recents-swipe is **out of scope**: removing the task destroys
  the FlutterEngine and therefore the Dart isolate. A durable-job design
  (headless isolate / WorkManager) would be needed for that.
* Success persists `bg_last_generated_json` + `bg_last_generated_markdown`
  through `PreferencesService`; the "Post Ready" tap in `app.dart` reads them
  so it can still open the post after process recreation. `reset`/`cancel`
  clear them; a failed attempt leaves the previous post openable.
* `GenerateViewModel.didChangeAppLifecycleState` counts only `paused` and
  `hidden` as backgrounded; `inactive` is transient UI chrome and used to fire
  completion notifications while the app was still on screen.
* Notification copy is deliberately generic — no pasted source, no key.
  `GenerationNotifier` is the test seam.
* **Completion row after the activity is gone**: it stays as a handoff but is
  `autoCancel: true`, carries the `generated_post` payload and `open_app` /
  `copy_again` actions (requires `ActionBroadcastReceiver` in the manifest).
  `app.dart` opens the persisted post (cold start included) or copies it.
  `NotificationService` buffers a tap delivered before `app.dart` assigns
  `onAction` — `main.dart:67` initializes notifications before `runApp` — and
  replays it once on assignment.
* **Activity teardown**: finishing the activity still cancels generation
  (`GenerateViewModel.ref.onDispose` cancels the attempt token); the progress
  row is removed by `stopWithTask="true"` and additionally by
  `MainActivity.onDestroy` → `stopService(ForegroundService.class)` as a guard
  against the Dart `unawaited(end())` being cut short by engine teardown.

## Routing

`lib/config/routes/app_router.dart:16`

* `ShellRoute` tabs inside `ModernAppShell:52`: `/generate` `GenerateScreen`, `/card-generator` `CardGeneratorScreen` (requires `CardBrief`), `/publish` `PublishHubScreen`, `/usage` `UsageScreen`, `/settings` `SettingsScreen` — 5 tabs (`ModernAppShell` `lib/ui/features/shell/views/modern_app_shell.dart:52` 60dp).
* Full-screen outside shell: `/reading-mode` (curatedPost), `/pill-manager`, `/hashtag-manager`, `/widgets`, `/carousel`, `/brand-kit`, `/debug-logs`, `/search-diagnostics`, `/sessions`, `/facebook-compose`, `/facebook-history`, `/facebook-calendar`, `/facebook-performance`, `/facebook-diagnostics`, `/facebook-drafts`, `/facebook-comments`, `/facebook-workflows`.
* Canonical paths live in `RoutePaths` (`lib/config/routes/app_router.dart:33`); widget deep links (`oreamnos://…`) map through `RoutePaths.forWidgetUri` / `forPlatformRoute`. There is no `/library` route (constant removed; a Library screen is Phase-2 backlog).

## State & DI

* **Riverpod** `ProviderScope` `lib/main.dart:26` — `generateViewModelProvider` (`NotifierProvider<GenerateViewModel, GenerateUiState>` `lib/ui/features/generate/view_models/generate_view_model.dart:44` `extends Notifier<GenerateUiState> with WidgetsBindingObserver:49`), `cardGeneratorViewModelProvider` (`NotifierProvider<CardGeneratorViewModel, CardGeneratorState>` `lib/ui/features/card_generator/view_models/card_generator_view_model.dart:36`), `settingsViewModelProvider` (`NotifierProvider<SettingsNotifier, SettingsState>` `lib/ui/features/settings/view_models/settings_view_model.dart:11`). Services via `getIt<UsageService>` + `getIt<TokenUsageSideChannel>` + `ref.read(settingsViewModelProvider)`. Tests `ProviderScope` + `getIt` mocks `test/helpers/test_helpers.dart:48`.
* **get_it + injectable** — `@lazySingleton` `ApiClient`, `TokenUsageSideChannel`, `CardDataExtractor`, `ExportService`, `IContentRepository`/`ICardRepository`/`ISettingsRepository`/`IUsageRepository`, `WebScraperService`, `ProviderApiService`, `PreferencesService`, `LogService`, `UsageService` `lib/core/di/injection.config.dart:50`. `LogService` injectable `lib/data/services/log_service.dart:98`.

## Network

`lib/core/network/api_client.dart:13` `@lazySingleton ApiClient`

```dart
Dio(BaseOptions(
  connectTimeout: 15s, sendTimeout: 15s, receiveTimeout: 15s,
  headers: {Content-Type: application/json},
)) // api_client.dart:16
..interceptors.addAll([
  AuthInterceptor(),                     // extra apiKey/provider → ?key= or Bearer
  RetryInterceptor(dio, maxRetries:4, base 500ms, cap 60s, multiplier 2.0, jitter ±15%, honors Retry-After,
                   429 policy: ≤1 honoring retry only when Retry-After ≤ 10s, else propagate immediately
                   for ViewModel fallback; constants.dart maxRetriesOn429/retry429MaxWaitMs,
                   timeouts: receiveTimeout/sendTimeout NOT retried (aborted generation already burned
                   quota); connectionTimeout/connectionError retried (nothing processed)),
  ErrorMappingInterceptor(),             // 429→RateLimitFailure, 401/403→AuthFailure, ≥500→NetworkFailure, extra['failure']
  if(kDebugMode) LoggingInterceptor(),   // [DIO] →/←/✗ last
])
// Generation requests override the pooled 15s receive window per-request with
// AppConstants.generationReceiveTimeout (90s) — Gemini generateContent streams
// nothing until the model finishes, so 15s abandoned mid-generation attempts
// (one tap → up to 5 counted requests). Short calls (extractCardData/
// rewriteField) use shortGenerationReceiveTimeout (60s). ApiClient.post/get
// forward a top-level dio `cancelToken` (NOT an Options field in dio 5).
```

* **Resilience (2026-11)**: `GenerateViewModel` runs a **silent fallback chain** on `RateLimitFailure`/`PaymentRequiredFailure` — `gemini→groq→openRouter→cerebras` ≤4 hops via `_switchToNextHealthyProvider` (skips keyless providers) shows inline `fallbackNotice` in `EnhancedLoadingCard`; `RateLimitDialog` only on full chain exhaustion. **The hop is VOLATILE:** the caller passes `forceProvider` (`_resolveModelId` picks the hop provider's stored model or its default — never another provider's selected model), so a rate-limit burst leaves the user's persisted `selectedProvider`/`selectedModel` untouched; persistent switching lives only in the explicit `retryWithProvider` dialog path. Per-provider **persisted cooldown** — `RateLimitGuard` (`lib/data/services/rate_limit_guard.dart`, `rate_limit_v1` SharedPreferences, survives restarts) — replaced the old in-memory map; semantics: RPM-ish `RetryInfo` waits (≤15min) close inside the near-minute window (floor 5s, cap 90s); RPD-suspect waits close at the real Pacific-midnight reset, never past it (so the next user request after the reset is allowed); never shortens an active guard; `clearOnSuccess` reopens after a good generation. **Squeeze**: `GenerationPromptManager.squeezeForGemini` (whitespace normalization of scraped text — `squeezeTextForGemini`/`squeezeForGemini`, `generation_prompt_manager.dart:518-540`) is applied in `generatePost` for Gemini; `GeminiCurator`/`OpenAICompatibleCurator` cap the generation output token limit per `PromptLength` (`AppConstants.generationMaxTokensShort/Medium/Long = 400/1200/2400`, `generationMaxTokensFor`, `constants.dart:71-89`; wired to Gemini `generationConfig.maxOutputTokens` and OpenAI `max_tokens`); the rate-limit dialog surfaces Gemini's daily reset (`_waitMessageFor`, `Gemini quota exhausted — resets in Xh Ym (midnight PT)`); pre-flight `generatePost` hops to a healthy fallback or surfaces the reset **without firing a request** when the selected provider is guarded. Share-initiated generations auto-retry ≤2× on transient failures (`NetworkFailure`/`TimeoutException`/`TwitterExtractionException`, backoff 1.5s/3s) under a combined attempt budget `_maxAttemptsPerShare = 4` (share retries + fallback hops share the cap, `_canAttemptMore`) before surfacing one-tap retry (`test/unit/generate_view_model_share_retry_test.dart`).
* **Cancellation (2026-11)**: every generation/refine/vision attempt carries a `CancelToken` (`_newAttemptToken(sessionId)` — a new session cancels the previous token) passed through `IContentRepository` → `IContentCurator` → `ApiClient.post`. Cancel sources: supersede (new tap/share/refine), VM 90s receive window expiry, `reset()`, vision 60s timeout, `ref.onDispose`. Orphaned requests no longer burn provider quota in the background.
* **Kick-off time normalisation (2026-11)**: `KickoffTimeNormalizer` (`lib/domain/services/kickoff_time_normalizer.dart`) converts UK wall-clock times to Malaysia Time (UTC+8) **before** the curator sees the source, because small fallback models get DST arithmetic wrong and `keepStructure` forbids changing numbers. Rules: explicit `GMT`/`UTC` +8h, `BST` +7h, output `HH:mm waktu Malaysia`; a bare time converts only for a known UK outlet plus a kick-off cue; `CET`/`ET`/`PT`/`AEST` and already-labelled `MYT`/`waktu Malaysia` are untouched; cross-midnight conversions shift the weekday. `ContentRepository.generateStructuredPost`/`refinePost` normalise `content`, `researchDigest`, the original post and the model output (`convertTimes`, default on, exposed as the Generate screen **Malaysia Time** switch); `CardDataExtractor` normalises the brief and `VisionCuratorChain` post-checks output. The generation/refinement/card prompts carry the same rule (with a `keepStructure` exception) as a second guard.
* **Share intent (2026-11)**: `ShareIntentService.initialize()` must NOT call `reset()` before `getInitialMedia()` — purging first destroys the fresh cold-start share (regression from the pre-init-purge). Order: `getInitialMedia` → load persisted fingerprint (`share_initial_fingerprint` SharedPreferences key, loaded via `_loadFingerprint`) → `handleSharedMedia(isInitial: true)` → reset plugin **and** native activity intent. The fingerprint (`normalizeDedupKey` — strips tracking params/casing/whitespace) suppresses Android cached-process *stale replays* on both paths within a 30s window; a key already seen on the stream is also suppressed when a late initial delivery resolves. The 1500ms transient dedup window is unchanged. `app.dart` `_inFlightShareContent` stays pinned for the whole `handleExternalSharedInput` await instead of expiring on a timer, and `MainActivity` clears `EXTRA_TEXT`/`EXTRA_STREAM` from the activity intent (via `onNewIntent` + the `oreamnos_share_intent` `clearIntent` method channel) so `receive_sharing_intent`'s `onAttachedToActivity` cannot replay an old share. `GenerateViewModel.handleExternalSharedInput` dedups on the same normalized key: it ignores a replay while generating/researching **and** while the finished post is on screen (a replay must not wipe a result already recorded in Usage); `reset()`/`cancelGeneration()`/an explicit user generation release that ownership. The generation watchdog is armed before any pre-flight await so no `generating` state is left without a terminal fallback.

* **Daily Quota Visibility (2026-10)**: `DailyUsageService` `@lazySingleton` `lib/data/services/daily_usage_service.dart` persists a compact per-day counter map (`daily_usage_v1` SharedPreferences `{ "<pacificDayKey>": { "<provider>:<model>": count } }`) — day rolls over at midnight Pacific (Google's RPD reset), dependency-free US-DST helper. Every attempt (success + `429`-burned failures) is counted via `UsageService.logUsage` (single funnel, `vision` pseudo-provider excluded) since the 50-cap log history can't derive daily counts. Free-tier budget table (estimated, tracks current AI Studio figures): `2.0-flash/-lite`→1500, `2.5-flash`→1000, `2.5-flash-lite`→1000, unknown→`AppConstants.defaultDailyQuota` 500; amber at `dailyQuotaWarnThreshold` 0.8, red at 100%. Usage tab card "DAILY QUOTA — GEMINI (EST.)" shows `LinearProgressIndicator` bars per model + "Resets in Xh Ym (midnight PT)" footer; device-local estimate only (real quota is per Google project, other keys included). Test `test/unit/daily_usage_service_test.dart` (`@ignoreParam`-injected `DailyUsageClock` override for rollover tests).
* Curators (`GeminiCurator:15`, `OpenAICompatibleCurator:15`) inject `ApiClient` (fallback `?? ApiClient()`), call `_client.post(path, data:{system_instruction, contents, generationConfig:{responseMimeType, responseSchema}}, options: Options(extra:{apiKey, provider}))` `lib/data/services/curators/gemini_curator.dart:62` — `GenerationPromptManager.jsonSchema` wired to Gemini `responseSchema` / OpenAI `json_schema strict`. Tokens via side-channel `TokenUsageSideChannel` `lib/data/services/token_usage_side_channel.dart:1` (`usageMetadata/total_tokens`).
* `WebScraperService:10` `@lazySingleton WebScraperService(this._client)` → `_client.get<String>(url, Options(headers User-Agent/Accept, responseType plain, receiveTimeout 8s))` `web_scraper_service.dart:41`; `ProviderApiService:18` similarly via Dio (previously `http`, probe moved `tool/dev/scrape_probe.dart`).
* `GenerationPromptManager:6` (feed JSON `{title, body, source}`) vs `CardPromptManager:6` (16 template schemas `lib/domain/services/card_prompt_manager.dart:47` with lexicon 37 terms `card_prompt_manager.dart:13` + `template_intent`).

## Error Model

`lib/core/error/failures.dart:3`

```dart
sealed class Result<T> { fold(...) } // Success<T>(value) | Error<T>(failure) }
sealed class Failure { NetworkFailure | ParseFailure | RateLimitFailure | AuthFailure | ServerFailure | UnknownFailure }
```

*Active via `IContentRepository` `lib/core/repositories/content_repository.dart:52` `Result<CuratedPost>` → `GenerateViewModel` `lib/ui/features/generate/view_models/generate_view_model.dart:382` `repoResult is ResultError → failure is RateLimitFailure` (no `contains('429')`), + `refineContent:585`. `ErrorMappingInterceptor:23` `extra['failure']` → `ContentRepository._mapError:44`. `test/unit/interceptors_test.dart:6` asserts mapping.*

## Secrets

`lib/data/services/preferences_service.dart` — API keys `flutter_secure_storage` AES-256 `encryptedSharedPreferences:true` `main.dart:42` + prefs `shared_preferences`. Never log keys.

## Testing & CI

* `test/helpers/test_helpers.dart` — `FlutterSecureStorage.setMockInitialValues({})` + `SharedPreferences.setMockInitialValues({})` + `ProviderScope` overrides.
* `test/` 1166 tests: Curators + error paths, Renderers 13 `CardCanvasDispatcher` (including `ImagePosition` 10 branch + `watermark` drag/size + `opacity/blur/badge`), `CardDataExtractor`, `JsonCleaner`, Interceptors (`429→RateLimitFailure` typed + timeout retry policy), `UsageService`/`LogService` capped 50/200, `DailyUsageService` Pacific-day budgets, `GenerateViewModel` (`Notifier<GenerateUiState>` + `contentRepositoryProvider` mock + share retry + volatile fallback), `ShareIntentService` fingerprint stale-replay, `TokenUsageSideChannel` side-channel. `test/widget_test.dart` 5-tab nav widget tests.
* `.github/workflows/ci.yaml:20` — `3.47.1` stable → `flutter pub get` → `dart format --output=none --set-exit-if-changed .` → `flutter analyze` (0 issues) → `flutter test --coverage` → `dart run build_runner build` (freezed/json/injectable).

## Conventions

* `freezed` + `json_serializable` codegen `dart run build_runner build --delete-conflicting-outputs`.
* File-scoped `file_path:line` citations (this doc uses them).
* No `TODO` in app code (`grep TODO` 0 hits) — backlog lives in `docs/` + this file.
