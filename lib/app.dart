import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/constants.dart';
import 'config/routes/app_router.dart';
import 'config/theme/app_theme.dart';
import 'core/di/injection.dart';
import 'data/models/ai_provider.dart';
import 'domain/models/app_theme_mode.dart';
import 'domain/models/card_brief.dart';
import 'domain/models/curated_post.dart';
import 'domain/models/facebook_page_insights.dart';
import 'domain/models/home_widget_snapshot.dart';
import 'domain/services/home_widget_snapshot_builder.dart';

import 'ui/features/settings/view_models/settings_view_model.dart';
import 'ui/features/generate/view_models/generate_state.dart';
import 'ui/features/generate/view_models/generate_view_model.dart';
import 'ui/features/facebook/view_models/facebook_view_model.dart';
import 'ui/features/update/view_models/update_state.dart';
import 'ui/features/update/view_models/update_view_model.dart';
import 'ui/features/update/widgets/update_dialog.dart';
import 'data/services/background_generation_guard.dart';
import 'data/services/facebook_history_service.dart';
import 'data/services/facebook_insights_refresher.dart';
import 'data/services/facebook_reminder_service.dart';
import 'data/services/daily_usage_service.dart';
import 'data/services/facebook_page_insights_store.dart';
import 'data/services/home_widget_service.dart';
import 'data/services/log_service.dart';
import 'data/services/preferences_service.dart';
import 'data/services/share_intent_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/usage_service.dart';
import 'ui/features/publish/view_models/facebook_drafts_view_model.dart';
import 'ui/features/publish/view_models/facebook_performance_view_model.dart';

/// Root application widget.
class OreamnosApp extends ConsumerStatefulWidget {
  const OreamnosApp({super.key});

  @override
  ConsumerState<OreamnosApp> createState() => _OreamnosAppState();
}

class _OreamnosAppState extends ConsumerState<OreamnosApp> {
  late final GoRouter _router;
  late final AppLifecycleListener _lifecycleListener;
  late final HomeWidgetService _homeWidget;
  late final BackgroundGenerationGuard _generationGuard;
  StreamSubscription<Uri?>? _widgetClicks;
  Timer? _widgetSyncDebounce;
  bool _widgetSyncInFlight = false;
  final Map<String, HomeWidgetPalette> _widgetPalettes = {};

  /// Content of the share currently being processed — guards against a
  /// slow double-delivery (stream bounce after the service dedup window)
  /// starting two generations of the same input. Shares with *different*
  /// content always supersede (session-id cancel model handles the rest).
  String? _inFlightShareContent;

  /// The update prompt is shown at most once per app session. "Later" only
  /// dismisses it; the next launch checks again.
  bool _updatePromptShown = false;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter();
    _homeWidget = getIt<HomeWidgetService>();
    _generationGuard = getIt<BackgroundGenerationGuard>();
    _listenForWidgetClicks();
    _lifecycleListener = AppLifecycleListener(
      onResume: () {
        // Cheap presence probe: a stale token or lost connection should be
        // visible before the user spends a minute composing a post. Don't
        // fan out Graph work until the probe says we're actually online.
        try {
          unawaited(
            ref
                .read(facebookViewModelProvider.notifier)
                .checkConnectionHealth()
                .then<void>((_) {
                  if (ref.read(facebookViewModelProvider).offline) return;
                  // A failed scheduled-post sync may have exhausted its
                  // 2s/8s/30s backoff while backgrounded. Retry on resume
                  // once the 15-minute floor passes.
                  unawaited(
                    ref
                        .read(facebookDraftProvider.notifier)
                        .reconcileIfStale()
                        .then<void>((_) {}, onError: (_) {}),
                  );
                  unawaited(
                    ref
                        .read(facebookInsightsRefresherProvider.notifier)
                        .refreshStale()
                        .then<void>((_) {}, onError: (_) {}),
                  );
                }, onError: (_) {}),
          );
        } catch (_) {}
        _syncReminders();
        // The widget shows "updated 2d ago" when stale; a resume is the first
        // moment we can refresh it. Also catches a theme changed on another
        // surface and the midnight Pacific quota reset.
        _syncHomeWidget();
      },
      // Debounced prefs writes must not be lost when the process is killed.
      onPause: _flushDebouncedStores,
      onDetach: _flushDebouncedStores,
    );

    // One reminder per scheduled post, refreshed whenever history changes.
    // The same listener keeps the home-screen widget's next-up in step.
    ref.listenManual(facebookHistoryProvider, (_, _) {
      _syncReminders();
      _scheduleHomeWidgetSync();
    });

    // Quota, drafts and connection state all feed the widget payload.
    ref.listenManual(
      facebookDraftsProvider,
      (_, _) => _scheduleHomeWidgetSync(),
    );
    ref.listenManual(
      usageNotifierProvider,
      (_, _) => _scheduleHomeWidgetSync(),
    );
    ref.listenManual(facebookViewModelProvider, (previous, next) {
      if (previous?.connectionRevision != next.connectionRevision ||
          previous?.status != next.status) {
        _scheduleHomeWidgetSync();
      }
    });
    ref.listenManual(settingsViewModelProvider, (previous, next) {
      if (previous?.themeMode != next.themeMode ||
          previous?.selectedModel != next.selectedModel ||
          previous?.selectedProvider != next.selectedProvider ||
          previous?.showWidgetSnippet != next.showWidgetSnippet) {
        _scheduleHomeWidgetSync();
      }
    });

    // Page reach follows the Performance range and its cached snapshot. The
    // provider's build() only reads the store, so listening never fetches.
    ref.listenManual(facebookPerformanceProvider, (previous, next) {
      if (previous?.days != next.days ||
          previous?.data?.fetchedAt != next.data?.fetchedAt) {
        _scheduleHomeWidgetSync();
      }
    });

    // Keep an in-flight generation alive while the app is backgrounded. A
    // foreground service raises the process to foreground priority so Android
    // cannot freeze (12+) or reap it mid-request. Driving it from the state
    // transition — rather than from every return path in the view model —
    // means success, error, rate limit, cancel, reset and the watchdog all
    // release it through the same edge.
    ref.listenManual(generateViewModelProvider, (previous, next) {
      final wasGenerating = previous?.isGenerating ?? false;
      if (next.isGenerating && !wasGenerating) {
        unawaited(_generationGuard.begin(label: _generationGuardLabel(next)));
      } else if (!next.isGenerating && wasGenerating) {
        unawaited(_generationGuard.end());
      }
    });

    // Automatic update check. Throttled to one lookup every six hours and
    // silent on failure — it must never delay or break startup.
    ref.listenManual(updateViewModelProvider, (previous, next) {
      if (next.status != UpdateStatus.available || _updatePromptShown) return;
      final release = next.latestRelease;
      if (release == null) return;
      _updatePromptShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final dialogContext = rootNavigatorKey.currentContext;
        if (dialogContext == null) return;
        showUpdateDialog(
          dialogContext,
          ref,
          release: release,
          currentVersion: next.currentVersion,
        );
      });
    });

    Future.microtask(() async {
      try {
        final notifier = ref.read(updateViewModelProvider.notifier);
        await notifier.init();
        await notifier.checkForUpdates();
      } catch (_) {
        // An update check must never affect launch.
      }
    });

    // Request notification permissions after app launch
    Future.microtask(() {
      try {
        NotificationService().requestPermission();
      } catch (_) {}
      _syncReminders();
      _syncHomeWidget();
    });

    // Route notification actions (tone quick chooser, open, copy) — must be set after DI.
    NotificationService().onAction = (payload, actionId) async {
      if (payload == 'facebook_scheduled_post') {
        if (mounted) {
          _router.go('${RoutePaths.facebookHistory}?tab=scheduled');
        }
        return;
      }
      // "Post Ready" uses a stable marker payload so a cold-start tap can be
      // routed without parsing it as a CuratedPost JSON blob.
      if (payload == NotificationService.generatedPostPayload) {
        if (actionId == 'copy_again') {
          await _copyPersistedGeneratedPost();
          return;
        }
        await _openPersistedGeneratedPost();
        return;
      }
      if (actionId == null || actionId == 'open_app') {
        if (payload != null && payload.isNotEmpty) {
          try {
            final jsonMap = jsonDecode(payload) as Map<String, dynamic>;
            final curated = CuratedPost.fromJson(jsonMap);
            if (mounted) {
              _router.go(RoutePaths.readingMode, extra: curated);
              return;
            }
          } catch (_) {}
        }
        await _openPersistedGeneratedPost();
        return;
      }
    };

    ShareIntentService().onSharedTextReceived = (text) {
      if (!mounted) return;
      final trimmed = text.trim();
      // Compare on the *normalized* logical key (tracking params / casing /
      // whitespace stripped) so a re-share that arrives in a different byte
      // form still dedups against an in-flight share of the same content.
      final dedupKey = ShareIntentService.normalizeDedupKey(trimmed);
      if (_inFlightShareContent == dedupKey) {
        // Identical share already being processed (double delivery).
        return;
      }
      _inFlightShareContent = dedupKey;

      // Defer to the first frame so the router/shell exists before the
      // share-driven navigation and generation kick off (cold-start race).
      // `_inFlightShareContent` stays pinned until `handleExternalSharedInput`
      // finishes (finally block below) rather than expiring on a short timer,
      // because real generations often take longer than a few seconds and a
      // late stream/initial replay arriving mid-flight or right after must
      // not restart generation.
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          if (!mounted) return;

          // Dismiss any open modal dialogs on root navigator
          try {
            rootNavigatorKey.currentState?.popUntil((route) => route.isFirst);
          } catch (_) {}

          // Route-to-card alias (Android `ShareRouterActivity` parity): shared
          // text starting with `card:` opens Card Studio directly with the
          // remainder as the headline. Everything else auto-generates.
          final lower = trimmed.toLowerCase();
          if (lower.startsWith('card:') || lower.startsWith('kad:')) {
            final headline = trimmed.substring(trimmed.indexOf(':') + 1).trim();
            if (headline.isNotEmpty) {
              final settings = ref.read(settingsViewModelProvider);
              final modelId = (settings.selectedModel?.isNotEmpty ?? false)
                  ? settings.selectedModel!
                  : settings.selectedProvider.defaultModelId;
              _router.go(
                RoutePaths.cardGenerator,
                extra: CardBrief(
                  headline: headline,
                  subtext: '',
                  provider: settings.selectedProvider,
                  modelId: modelId,
                ),
              );
              return;
            }
          }

          _router.go(RoutePaths.generate);
          final notifier = ref.read(generateViewModelProvider.notifier);
          await notifier.handleExternalSharedInput(trimmed);
        } finally {
          if (_inFlightShareContent == dedupKey) {
            _inFlightShareContent = null;
          }
        }
      });
    };
    ShareIntentService().initialize();
  }

  void _syncReminders() {
    try {
      final service = getIt<FacebookReminderService>();
      final records = ref.read(facebookHistoryProvider);
      unawaited(service.sync(records).then<void>((_) {}, onError: (_) {}));
    } catch (_) {}
  }

  /// Cold-start taps arrive as the launch intent, warm taps on the stream.
  /// Both carry a `oreamnos://` URI that maps onto an existing route.
  void _listenForWidgetClicks() {
    if (!_homeWidget.isSupported) return;
    try {
      _widgetClicks = _homeWidget.clicks.listen(_openWidgetUri);
    } catch (_) {}
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final uri = await _homeWidget.initialLaunchUri();
      _openWidgetUri(uri);
    });
  }

  void _openWidgetUri(Uri? uri) {
    if (!mounted) return;
    final location = RoutePaths.forWidgetUri(uri);
    if (location == null) return;
    _router.go(location);
  }

  /// Coalesces a burst of provider updates (a reconcile writes history several
  /// times) into one widget write.
  void _scheduleHomeWidgetSync() {
    if (!_homeWidget.isSupported) return;
    _widgetSyncDebounce?.cancel();
    _widgetSyncDebounce = Timer(
      const Duration(milliseconds: 400),
      () => unawaited(_syncHomeWidget()),
    );
  }

  Future<void> _syncHomeWidget() async {
    if (!_homeWidget.isSupported || !mounted || _widgetSyncInFlight) return;
    _widgetSyncInFlight = true;
    try {
      final settings = ref.read(settingsViewModelProvider);
      final connection = ref.read(facebookViewModelProvider);
      final records = ref.read(facebookHistoryProvider);
      final drafts = ref.read(facebookDraftsProvider);
      final now = DateTime.now();

      DailyUsageService? daily;
      if (getIt.isRegistered<DailyUsageService>()) {
        daily = getIt<DailyUsageService>();
      }

      // Page insights are read straight from the cache. A widget write must
      // never trigger a Graph call, so this listens to the store, not to
      // `ensureLoaded()`/`refresh()` on the Performance notifier.
      FacebookPageInsights? pageInsights;
      var pageRangeDays = 28;
      final pageInsightsByRange = <int, FacebookPageInsights>{};
      if (getIt.isRegistered<PreferencesService>() &&
          getIt.isRegistered<FacebookPageInsightsStore>()) {
        pageRangeDays = getIt<PreferencesService>().facebookPerformanceDays;
        final pageId = connection.activePageId;
        if (pageId.isNotEmpty) {
          final store = getIt<FacebookPageInsightsStore>();
          pageInsights = store.load(pageId, days: pageRangeDays);
          // Per-widget ranges read the cache only, exactly like the global
          // range: a widget write must never trigger a Graph call.
          for (final days in const [7, 28, 90]) {
            final cached = days == pageRangeDays
                ? pageInsights
                : store.load(pageId, days: days);
            if (cached != null) pageInsightsByRange[days] = cached;
          }
        }
      }

      // One entry per provider so the quota widget can show any two side by
      // side, including a provider that recorded nothing today. Only Gemini
      // carries a budget; the rest are counts.
      final quotas = <HomeWidgetQuota>[];
      if (daily != null) {
        final resetAt = now.add(daily.timeUntilPacificReset());
        final byProvider = <String, List<ProviderQuota>>{};
        for (final quota in daily.todayQuotaForAll()) {
          (byProvider[quota.providerId] ??= <ProviderQuota>[]).add(quota);
        }
        for (final provider in AiProvider.values) {
          final id = provider.name.toLowerCase();
          final models = byProvider[id] ?? const <ProviderQuota>[];
          final chosen = _preferredQuota(
            models,
            id == 'gemini' ? settings.selectedModel : null,
          );
          final budget = chosen?.budget;
          quotas.add(
            HomeWidgetQuota(
              providerId: id,
              displayName: provider.displayName,
              modelId: _shortModel(chosen?.modelId),
              requestsToday: chosen?.requestsToday ?? 0,
              budget: budget,
              average: chosen == null
                  ? null
                  : daily.averageFor(id, chosen.modelId),
              resetAt: budget == null ? null : resetAt,
            ),
          );
        }
      }

      final activeProvider = settings.selectedProvider.name.toLowerCase();
      final snapshot = const HomeWidgetSnapshotBuilder().build(
        now: now,
        records: records,
        quotas: quotas,
        pageName: connection.pageName,
        pageConnected: connection.isConnected,
        pageExpired: connection.isExpired,
        draftCount: drafts.length,
        palette: _paletteFor(settings.themeMode),
        activeProvider: activeProvider,
        fallbackProvider: settings.selectedProvider.nextFallback.name
            .toLowerCase(),
        pages: [
          for (final page in connection.pages)
            HomeWidgetPage(id: page.id, name: page.name),
        ],
        draftTitle: drafts.isEmpty ? '' : drafts.first.text,
        draftTitles: [for (final draft in drafts) draft.text],
        draftUpdatedAt: drafts.isEmpty ? null : drafts.first.updatedAt,
        showSnippet: settings.showWidgetSnippet,
        warnFraction: AppConstants.dailyQuotaWarnThreshold,
        pageInsights: pageInsights,
        pageRangeDays: pageRangeDays,
        pageInsightsByRange: pageInsightsByRange,
      );
      await _homeWidget.push(snapshot);
    } catch (_) {
      // A widget write must never surface to the user.
    } finally {
      _widgetSyncInFlight = false;
    }
  }

  /// The model a provider's widget tile should speak for: the app's selected
  /// model when it ran, otherwise the busiest one. Guessing would make the
  /// quota look wrong.
  ProviderQuota? _preferredQuota(
    List<ProviderQuota> models,
    String? preferred,
  ) {
    if (models.isEmpty) return null;
    final target = _normalizeModel(preferred);
    if (target.isNotEmpty) {
      for (final model in models) {
        if (_normalizeModel(model.modelId) == target) return model;
      }
    }
    return models.first;
  }

  /// Recorded ids are sometimes `models/gemini-2.5-flash`, sometimes the bare
  /// name; compare them in the one shape the quota widget understands.
  static String _normalizeModel(String? modelId) {
    var value = (modelId ?? '').trim().toLowerCase();
    if (value.startsWith('models/')) {
      value = value.substring('models/'.length);
    }
    return value;
  }

  /// `gemini-2.5-flash` → `2.5-flash`; the widget has no room for the vendor.
  static String _shortModel(String? modelId) {
    var value = (modelId ?? '').trim().toLowerCase();
    if (value.startsWith('models/')) {
      value = value.substring('models/'.length);
    }
    return value.startsWith('gemini-')
        ? value.substring('gemini-'.length)
        : value;
  }

  /// Palm-sized mirror of the app palette. Dynamic colour is intentionally
  /// skipped: the widget has to render the same way for a background update
  /// that has no `DynamicColorBuilder` context, and the nine curated palettes
  /// are the app's actual identity.
  HomeWidgetPalette _paletteFor(AppThemeMode mode) {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final key = '${mode.name}:${brightness.name}';
    final cached = _widgetPalettes[key];
    if (cached != null) return cached;

    final theme = switch (mode) {
      AppThemeMode.light => AppTheme.light(),
      AppThemeMode.dark => AppTheme.dark(),
      AppThemeMode.deepBlue => AppTheme.deepBlue(),
      AppThemeMode.midnightNoir => AppTheme.midnightNoir(),
      AppThemeMode.solarizedLight => AppTheme.solarizedLight(),
      AppThemeMode.cyberpunk => AppTheme.cyberpunk(),
      AppThemeMode.matchday => AppTheme.matchday(),
      AppThemeMode.forest => AppTheme.forest(),
      AppThemeMode.system =>
        brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
    };
    final scheme = theme.colorScheme;
    final palette = HomeWidgetPalette(
      surface: scheme.surface.toARGB32(),
      onSurface: scheme.onSurface.toARGB32(),
      muted: scheme.onSurfaceVariant.toARGB32(),
      primary: scheme.primary.toARGB32(),
      // No warning token exists in ColorScheme; amber deepens on light
      // surfaces so small widget text keeps AA contrast against `surface`.
      warning: brightness == Brightness.dark ? 0xFFF59E0B : 0xFFB45309,
      error: scheme.error.toARGB32(),
    );
    _widgetPalettes[key] = palette;
    return palette;
  }

  /// Forces pending debounced prefs writes to disk before the OS can freeze
  /// or kill the process.
  void _flushDebouncedStores() {
    try {
      if (getIt.isRegistered<LogService>()) {
        unawaited(getIt<LogService>().flush());
      }
      if (getIt.isRegistered<UsageService>()) {
        unawaited(getIt<UsageService>().flush());
      }
      if (getIt.isRegistered<FacebookHistoryService>()) {
        unawaited(getIt<FacebookHistoryService>().flush());
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _widgetSyncDebounce?.cancel();
    _widgetClicks?.cancel();
    _lifecycleListener.dispose();
    // Never leave the foreground service (and its ongoing row) behind when the
    // shell goes away.
    unawaited(_generationGuard.end());
    ShareIntentService().dispose();
    _router.dispose();
    super.dispose();
  }

  /// Opens the post captured for "Post Ready", even if the app was killed and
  /// restarted since the notification was shown. Falls back to the Generate tab
  /// when no post is persisted.
  Future<void> _openPersistedGeneratedPost() async {
    if (!mounted) return;
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(AppConstants.keyBgLastGeneratedJson);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final jsonMap = jsonDecode(jsonStr) as Map<String, dynamic>;
        _router.go(
          RoutePaths.readingMode,
          extra: CuratedPost.fromJson(jsonMap),
        );
        return;
      } catch (_) {}
    }
    final markdown = prefs.getString(AppConstants.keyBgLastGeneratedMarkdown);
    if (markdown != null && markdown.isNotEmpty) {
      _router.go(RoutePaths.readingMode, extra: markdown);
      return;
    }
    _router.go(RoutePaths.generate);
  }

  /// "Copy" action on the "Post Ready" row. Copies the formatted post rather
  /// than the raw JSON payload; the markdown copy is the fallback.
  Future<void> _copyPersistedGeneratedPost() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(AppConstants.keyBgLastGeneratedJson);
    String? text;
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final curated = CuratedPost.fromJson(
          jsonDecode(jsonStr) as Map<String, dynamic>,
        );
        text = curated.toPlainTextFiltered(
          showTitle: true,
          showHashtags: true,
          showSource: true,
        );
      } catch (_) {}
    }
    text ??= prefs.getString(AppConstants.keyBgLastGeneratedMarkdown);
    if (text != null && text.isNotEmpty) {
      await NotificationService().copyToClipboard(text);
    }
  }

  /// Notification copy for the keep-alive row. Deliberately generic: the pasted
  /// source and any credential must never reach a lock-screen notification.
  String _generationGuardLabel(GenerateUiState state) =>
      state.status == GenerateState.researching
      ? 'Researching the web…'
      : 'Generating post…';

  @override
  Widget build(BuildContext context) {
    final settingsViewModel = ref.watch(settingsViewModelProvider);
    final themeMode = settingsViewModel.isInitialized
        ? settingsViewModel.themeMode
        : AppThemeMode.system;

    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        final ThemeData themeData;
        final ThemeData? darkThemeData;
        final ThemeMode materialThemeMode;

        switch (themeMode) {
          case AppThemeMode.light:
            themeData = AppTheme.light(dynamicColorScheme: lightDynamic);
            darkThemeData = null;
            materialThemeMode = ThemeMode.light;
          case AppThemeMode.dark:
            themeData = AppTheme.dark(dynamicColorScheme: darkDynamic);
            darkThemeData = null;
            materialThemeMode = ThemeMode.dark;
          case AppThemeMode.deepBlue:
            themeData = AppTheme.deepBlue();
            darkThemeData = null;
            materialThemeMode = ThemeMode.dark;
          case AppThemeMode.midnightNoir:
            themeData = AppTheme.midnightNoir();
            darkThemeData = null;
            materialThemeMode = ThemeMode.dark;
          case AppThemeMode.solarizedLight:
            themeData = AppTheme.solarizedLight(
              dynamicColorScheme: lightDynamic,
            );
            darkThemeData = null;
            materialThemeMode = ThemeMode.light;
          case AppThemeMode.cyberpunk:
            themeData = AppTheme.cyberpunk();
            darkThemeData = null;
            materialThemeMode = ThemeMode.dark;
          case AppThemeMode.matchday:
            themeData = AppTheme.matchday(dynamicColorScheme: lightDynamic);
            darkThemeData = null;
            materialThemeMode = ThemeMode.light;
          case AppThemeMode.forest:
            themeData = AppTheme.forest();
            darkThemeData = null;
            materialThemeMode = ThemeMode.dark;
          default:
            themeData = AppTheme.light(dynamicColorScheme: lightDynamic);
            darkThemeData = AppTheme.dark(dynamicColorScheme: darkDynamic);
            materialThemeMode = ThemeMode.system;
        }

        return MaterialApp.router(
          title: AppConstants.appName,
          theme: themeData,
          darkTheme: darkThemeData,
          themeMode: materialThemeMode,
          routerConfig: _router,
          debugShowCheckedModeBanner: false,
        );
      },
    );
  }
}
