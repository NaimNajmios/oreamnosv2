import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/error/exception_mapper.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/repositories/content_repository.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/card_data_extractor.dart';
import 'package:oreamnos/data/services/daily_usage_service.dart';
import 'package:oreamnos/data/services/gemma_model_manager.dart';
import 'package:oreamnos/data/services/gemma_vision_extractor.dart';
import 'package:oreamnos/data/services/generation_notifier.dart';
import 'package:oreamnos/data/services/local_ocr_extractor.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/notification_service.dart';
import 'package:oreamnos/data/services/rate_limit_guard.dart';
import 'package:oreamnos/data/services/share_intent_service.dart';
import 'package:oreamnos/data/services/token_usage_side_channel.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/models/research_context.dart';
import 'package:oreamnos/domain/models/title_rewrite_style.dart';
import 'package:oreamnos/domain/models/usage_log.dart';
import 'package:oreamnos/domain/models/vision_failure.dart';
import 'package:oreamnos/domain/services/football_ocr_parser.dart';
import 'package:oreamnos/domain/services/generation_prompt_manager.dart';
import 'package:oreamnos/domain/services/json_cleaner.dart';
import 'package:oreamnos/domain/services/kickoff_time_normalizer.dart';
import 'package:oreamnos/domain/services/ocr_card_mapper.dart';
import 'package:oreamnos/domain/services/title_rewrite_validator.dart';
import 'package:oreamnos/domain/repositories/search_repository.dart';
import 'package:oreamnos/domain/services/enrich_context_usecase.dart';
import 'package:oreamnos/domain/services/input_parser.dart';
import 'package:oreamnos/domain/services/intent_classifier.dart';
import 'package:oreamnos/data/services/twitter_extractor.dart';
import 'package:oreamnos/data/services/twitter_article_enricher.dart';
import 'package:oreamnos/core/utils/shared_content_parser.dart';
import 'package:oreamnos/core/utils/url_detector.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/vision_curator_chain.dart';
import 'package:oreamnos/data/services/vision_image_prep.dart';
import 'package:oreamnos/domain/models/vision_mode.dart';
import 'package:oreamnos/domain/services/vision_extractor.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_state.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import 'generate_state.dart';

enum GenerateState {
  idle,
  researching,
  generating,
  success,
  error,
  rateLimited,
}

enum GeneratingStep { idle, scraping, prompting }

class ValidationResult {
  final bool isValid;
  final String? message;

  /// The key already read during validation. Reused by the caller so a single
  /// generation attempt reads secure storage once, not twice.
  final String? apiKey;

  const ValidationResult.valid({this.apiKey}) : isValid = true, message = null;
  const ValidationResult.invalid(this.message) : isValid = false, apiKey = null;
}

final generateViewModelProvider =
    NotifierProvider<GenerateViewModel, GenerateUiState>(GenerateViewModel.new);

enum PromptLength { short, medium, long }

class GenerateViewModel extends Notifier<GenerateUiState>
    with WidgetsBindingObserver {
  late final UsageService _usageService;
  late final RateLimitGuard _guard;
  late final GenerationNotifier _notifier;
  bool _isBackgrounded = false;
  int _generationSessionId = 0;

  /// Native OCR job for the current scan. Superseded jobs are cancelled so a
  /// slow recognizer cannot burn CPU after the user picks another image.
  String? _activeOcrRequestId;

  /// Logical key of the share currently driving generation. A duplicate
  /// delivery of the same content while it is still generating must not
  /// start a second session: overlapping attempts cancel each other's tokens
  /// and leave the UI stranded on the loading card.
  String? _activeShareInput;

  /// Input used by the last generation, so "View context → Re-run" can repeat
  /// the same post with a corrected research query.
  String? _lastGenerationInput;

  /// True when the last generation ran with link extraction switched off
  /// (detected-link chip dismissed in the UI). A provider-fallback retry
  /// must repeat that choice instead of quietly fetching the link again.
  bool _lastGenerationIgnoredLink = false;

  /// Style of a title rewrite that ended rate-limited, so the Rate Limit
  /// dialog's retry repeats the *title* rewrite (with the chosen fallback
  /// provider) instead of regenerating the whole post. Cleared on success,
  /// on a fresh generation, on cancel/reset, and when consumed.
  TitleRewriteStyle? _pendingTitleRewrite;

  /// Original title anchor for style rewrites. Every style tap rewrites this
  /// title (grounded in the generated body) instead of compounding on the
  /// previous AI rewrite. Keyed by body so a refined/regenerated post resets
  /// it automatically; manual title edits clear it explicitly.
  String? _titleAnchor;
  String? _titleAnchorBody;

  void _clearTitleAnchor() {
    _titleAnchor = null;
    _titleAnchorBody = null;
  }

  String _titleAnchorFor(CuratedPost post) {
    final existing = _titleAnchor;
    if (_titleAnchorBody == post.bodyMarkdown &&
        existing != null &&
        existing.trim().isNotEmpty) {
      return existing;
    }
    _titleAnchor = post.title;
    _titleAnchorBody = post.bodyMarkdown;
    return post.title;
  }

  /// Extra attempts for share-initiated generations on transient failures
  /// (flaky FxTwitter, network gap right after app resume). Non-share
  /// generations keep single-shot semantics.
  static const int _maxShareRetries = 2;
  static const List<int> _shareRetryDelaysMs = [1500, 3000];

  /// Maximum automatic provider hops in the silent fallback chain
  /// (gemini → groq → openRouter → cerebras). Full chain length.
  static const int _maxFallbackHops = 4;

  /// Combined attempt budget for share-initiated generations: share retries
  /// and provider fallbacks share one cap so a burst cannot chain
  /// `_maxFallbackHops × _maxShareRetries` sequential 30s+ generations
  /// inside a single share handling.
  static const int _maxAttemptsPerShare = 4;

  /// Safety-net watchdog for the whole generation pipeline. The AI request
  /// already carries a receive window (`AppConstants.generationReceiveTimeout`)
  /// that cancels its own attempt, so this exists for the awaits *around* the
  /// AI call (Twitter scrape, tweet enrichment, article scrape, research
  /// enrichment) that had no ceiling — without it a hung step used to leave the
  /// UI stuck on the loading card's progress ceiling indefinitely.
  ///
  /// Mutable so tests can fire it without waiting 150s; production never
  /// changes it.
  static Duration generationWatchdogTimeout = const Duration(seconds: 150);

  Timer? _generationWatchdog;

  bool _canAttemptMore({
    required bool isFromShare,
    required int shareAttempt,
    required int fallbackDepth,
  }) {
    if (!isFromShare) return fallbackDepth < _maxFallbackHops;
    return shareAttempt + fallbackDepth < _maxAttemptsPerShare;
  }

  void _armGenerationWatchdog() {
    _disarmGenerationWatchdog();
    _generationWatchdog = Timer(
      generationWatchdogTimeout,
      _onGenerationWatchdog,
    );
  }

  void _disarmGenerationWatchdog() {
    _generationWatchdog?.cancel();
    _generationWatchdog = null;
  }

  void _onGenerationWatchdog() {
    _generationWatchdog = null;
    final isBusy =
        state.status == GenerateState.generating ||
        state.status == GenerateState.researching;
    if (!isBusy) return;
    // Force-cancel the in-flight attempt and land on a terminal error so the
    // loading card can never hang on its progress ceiling. The in-flight
    // pipeline observes the cancel and funnels into its own error handling.
    final token = _attemptCancelToken;
    if (token != null && !token.isCancelled) {
      token.cancel('Generation watchdog fired (session $_generationSessionId)');
    }
    // Invalidate the in-flight session. Every continuation after an await
    // checks its captured sessionId, so a cancelled request that returns late
    // drops its result instead of writing generating/researching state again
    // and resurrecting the loading card after this terminal state.
    _generationSessionId++;
    state = state.copyWith(
      status: GenerateState.error,
      generatingStep: GeneratingStep.idle,
      fallbackNotice: null,
      errorMessage: 'Generation did not complete in time. Please try again.',
      twitterExtractionUrl: null,
    );
  }

  /// Cancellation token for the in-flight network attempt. A newer session
  /// (new tap, share, refine, reset, dispose) cancels the previous attempt
  /// chain outright — orphaned requests otherwise keep burning provider
  /// quota in the background.
  CancelToken? _attemptCancelToken;

  CancelToken _newAttemptToken(int sessionId) {
    final stale = _attemptCancelToken;
    final token = CancelToken();
    _attemptCancelToken = token;
    if (stale != null && !stale.isCancelled) {
      stale.cancel('Superseded by a newer generation (session $sessionId)');
    }
    return token;
  }

  /// Cooldown per provider after a 429 — subsequent requests within the
  /// window skip the doomed provider entirely. Persisted in
  /// [RateLimitGuard]: RPM waits close in the near-minute window; RPD
  /// exhaustion closes until the real Pacific-midnight reset.
  bool _isCoolingDown(AiProvider provider) => _guard.isCoolingDown(provider);

  Future<void> _recordCooldown(AiProvider provider, int? retryDelayMs) =>
      _guard.recordCooldown(provider: provider, retryDelayMs: retryDelayMs);

  /// User-facing wait hint for a guarded provider. Explaining the reset
  /// time only for Gemini: it is the one provider with a real long
  /// (daily-reset) cooldown worth naming, unlike RPM retries.
  String? _waitMessageFor(AiProvider provider) {
    if (provider != AiProvider.gemini) return null;
    final daily = getIt.isRegistered<DailyUsageService>()
        ? getIt<DailyUsageService>()
        : null;
    if (daily == null) return null;
    final reset = daily.timeUntilPacificReset();
    if (reset <= Duration.zero) return null;
    final label = reset.inHours >= 1
        ? '${reset.inHours}h ${reset.inMinutes % 60}m'
        : '${reset.inMinutes}m';
    return 'Gemini quota exhausted — resets in $label (midnight PT).';
  }

  @override
  GenerateUiState build() {
    _usageService = getIt<UsageService>();
    _guard = getIt<RateLimitGuard>();
    _notifier = getIt.isRegistered<GenerationNotifier>()
        ? getIt<GenerationNotifier>()
        : const LocalGenerationNotifier();
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      _disarmGenerationWatchdog();
      final ocrRequest = _activeOcrRequestId;
      if (ocrRequest != null) {
        _activeOcrRequestId = null;
        if (ocrRequest.startsWith('vlm-')) {
          if (getIt.isRegistered<GemmaVisionExtractor>()) {
            getIt<GemmaVisionExtractor>().cancel(ocrRequest);
          }
        } else if (getIt.isRegistered<IStructuredVisionExtractor>()) {
          getIt<IStructuredVisionExtractor>().cancelStructured(ocrRequest);
        }
      }
      // Cancel any in-flight provider request — a disposed Notifier's state
      // will never be read, so the only sane outcome for the network call is
      // cancellation (this also stops background quota burn).
      final token = _attemptCancelToken;
      if (token != null && !token.isCancelled) {
        token.cancel('GenerateViewModel disposed');
      }
    });

    if (getIt.isRegistered<PreferencesService>()) {
      final prefs = getIt<PreferencesService>();
      final uppercaseTitle = prefs.lastUppercaseTitle;
      if (prefs.persistGenerationOptions) {
        final length = PromptLength.values.firstWhere(
          (e) => e.name == prefs.lastPromptLength,
          orElse: () => PromptLength.medium,
        );
        return GenerateUiState(
          promptLength: length,
          isResearchModeEnabled: prefs.lastIsResearchMode,
          keepStructure: prefs.lastKeepStructure,
          convertUkTimes: prefs.lastConvertUkTimes,
          uppercaseTitle: uppercaseTitle,
        );
      }
      // Uppercase is a display preference: remember it even when the broader
      // generation-options persistence is disabled.
      return GenerateUiState(uppercaseTitle: uppercaseTitle);
    }

    return const GenerateUiState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` is transient chrome — pulling the notification shade, a
    // permission dialog, the app switcher preview. Treating it as "background"
    // fired completion notifications while the user was still looking at the
    // app. Only a real background transition counts.
    _isBackgrounded =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
  }

  // Compatibility getters — proxy to Notifier state for callers using notifier
  GenerateState get status => state.status;
  // ignore: avoid_renaming_method_parameters
  GenerateState get generateState => state.status;
  GeneratingStep get generatingStep => state.generatingStep;
  CuratedPost? get curatedPost => state.curatedPost;
  String? get generatedContent => state.curatedPost?.rawMarkdown;
  bool get canUndo => state.canUndo;
  List<String> get recentInputs => state.recentInputs;
  String? get errorMessage => state.errorMessage;
  AiProvider? get suggestedFallbackProvider => state.suggestedFallbackProvider;
  String? get validationMessage => state.validationMessage;
  String? get twitterExtractionUrl => state.twitterExtractionUrl;
  String? get pendingInput => state.pendingInput;
  bool get isResearchModeEnabled => state.isResearchModeEnabled;
  List<String> get searchSources => state.searchSources;
  bool get showTitle => state.showTitle;
  bool get showHashtags => state.showHashtags;
  bool get showSource => state.showSource;
  PromptLength get promptLength => state.promptLength;
  bool get isExtractingImage => state.isExtractingImage;

  String? get formattedContent {
    final cp = state.curatedPost;
    if (cp == null) return null;
    return cp.toPlainTextFiltered(
      showTitle: state.showTitle,
      showHashtags: state.showHashtags,
      showSource: state.showSource,
    );
  }

  String? get formattedBody => state.curatedPost?.bodyMarkdown;
  SourceAttribution? get sourceAttribution => state.curatedPost?.source;

  String get _lengthInstruction {
    switch (state.promptLength) {
      case PromptLength.short:
        return 'Short and Direct. You MUST include ALL facts and meaning from the original content, but strip away all filler words. Be extremely direct and concise. DO NOT omit any key details or names.';
      case PromptLength.medium:
        return 'Medium and Natural. Translate and rewrite the original content naturally so it is easy to digest. Avoid stiff, literal translation phrasing, but ensure 100% of the original meaning is retained.';
      case PromptLength.long:
        return 'Long and Comprehensive. Extract EVERY available detail, minor fact, statistic, and quote from the source material to write a full-length, detailed article. DO NOT invent facts, DO NOT use external knowledge, and DO NOT add personal commentary, assumptions, or meaningless filler. The length must come ONLY from a deep, thorough extraction of the provided source.';
    }
  }

  void setPromptLength(PromptLength length) {
    state = state.copyWith(promptLength: length);
    if (getIt.isRegistered<PreferencesService>()) {
      final prefs = getIt<PreferencesService>();
      if (prefs.persistGenerationOptions) {
        prefs.setLastPromptLength(length.name);
      }
    }
  }

  AiProvider _getNextProvider(AiProvider current) => current.nextFallback;

  /// Resolves the model for [provider]:
  /// - the settings state's selection when the persisted provider matches
  ///   (the normal path — identical to the old `selectedModel ?: default`);
  /// - for a VOLATILE fallback hop to a different provider, that provider's
  ///   stored per-provider selection, else its default model — never the
  ///   other provider's selected model ID, which would be invalid there.
  String _resolveModelId(AiProvider provider, SettingsState settings) {
    if (settings.selectedProvider == provider) {
      final selected = settings.selectedModel;
      if (selected != null && selected.isNotEmpty) return selected;
    }
    try {
      if (getIt.isRegistered<PreferencesService>()) {
        final stored = getIt<PreferencesService>().getSelectedModel(provider);
        if (stored != null && stored.trim().isNotEmpty) return stored;
      }
    } catch (_) {}
    return provider.defaultModelId;
  }

  /// Walks the fallback chain from [failedProvider], skipping providers in
  /// cooldown and providers without an API key. Returns the first healthy
  /// candidate, or null when the whole chain is unavailable (→ last-resort
  /// dialog).
  ///
  /// The switch is VOLATILE: the caller only uses it for the current
  /// generation attempt set (via `forceProvider`), so the user's persisted
  /// provider selection survives a rate-limit burst. Persisting a provider
  /// switch is reserved for the explicit dialog path (`retryWithProvider`).
  Future<AiProvider?> _switchToNextHealthyProvider(
    AiProvider failedProvider,
  ) async {
    final settingsNotifier = ref.read(settingsViewModelProvider.notifier);
    var candidate = failedProvider.nextFallback;
    for (var hop = 0; hop < AiProvider.values.length; hop++) {
      if (candidate == failedProvider) break;
      if (!_isCoolingDown(candidate)) {
        final apiKey = await settingsNotifier.getApiKeyForProvider(candidate);
        if (apiKey != null && apiKey.isNotEmpty) {
          return candidate;
        }
      }
      candidate = candidate.nextFallback;
    }
    return null;
  }

  Future<void> retryWithProvider(AiProvider provider) async {
    final settingsNotifier = ref.read(settingsViewModelProvider.notifier);
    await settingsNotifier.setSelectedProvider(provider);
    // Ensure the fallback has a usable model: persist the provider default
    // when the user never picked one explicitly for this provider.
    final selectedModel = ref.read(settingsViewModelProvider).selectedModel;
    if ((selectedModel == null || selectedModel.isEmpty) &&
        provider.defaultModelId.isNotEmpty) {
      await settingsNotifier.setSelectedModel(provider.defaultModelId);
    }
    // Don't fire a doomed request when the fallback has no API key —
    // surface a named error so the user can configure it instead.
    final apiKey = await settingsNotifier.getApiKeyForProvider(provider);
    if (apiKey == null || apiKey.isEmpty) {
      final message =
          'API key not configured for ${provider.displayName}. Go to Settings → API Key.';
      state = state.copyWith(
        errorMessage: message,
        validationMessage: message,
        suggestedFallbackProvider: null,
        rateLimitWaitMessage: null,
        status: GenerateState.error,
      );
      return;
    }
    // A rate-limited title rewrite retries as a title rewrite, not as a
    // full regeneration from the pending input.
    final pendingTitleStyle = _pendingTitleRewrite;
    if (pendingTitleStyle != null) {
      _pendingTitleRewrite = null;
      await rewriteTitle(pendingTitleStyle, forceProvider: provider);
      return;
    }
    // Prefer the explicit pending input, but fall back to the last submitted
    // generation: reset()/cancelGeneration() clear pendingInput, and leaving
    // this a no-op used to strand the rate-limit dialog with no retry.
    final pi = state.pendingInput ?? _lastGenerationInput;
    if (pi != null) {
      // Repeat the previous attempt's link choice: a generation that ran
      // with the detected link switched off stays switched off on retry.
      await generatePost(
        pi,
        preparsed: _lastGenerationIgnoredLink
            ? ParsedSharedContent(
                urlType: UrlType.notUrl,
                accompanyingText: pi,
                originalInput: pi,
              )
            : null,
      );
      return;
    }
    state = state.copyWith(
      errorMessage: 'Nothing to retry. Enter news text or a URL to generate.',
      validationMessage:
          'Nothing to retry. Enter news text or a URL to generate.',
      suggestedFallbackProvider: null,
      rateLimitWaitMessage: null,
      status: GenerateState.error,
      generatingStep: GeneratingStep.idle,
    );
  }

  /// Repeats the last generation with a user-corrected research query.
  Future<void> rerunResearch(String query) async {
    final input = _lastGenerationInput;
    final corrected = query.trim();
    if (input == null || input.isEmpty || corrected.isEmpty) return;
    if (!state.isResearchModeEnabled) {
      state = state.copyWith(isResearchModeEnabled: true);
    }
    await generatePost(input, forceResearchQuery: corrected);
  }

  void toggleResearchMode() {
    final next = !state.isResearchModeEnabled;
    state = state.copyWith(isResearchModeEnabled: next);
    if (getIt.isRegistered<PreferencesService>()) {
      final prefs = getIt<PreferencesService>();
      if (prefs.persistGenerationOptions) {
        prefs.setLastIsResearchMode(next);
      }
    }
  }

  void toggleTitle() {
    state = state.copyWith(showTitle: !state.showTitle);
  }

  bool get uppercaseTitle => state.uppercaseTitle;

  void toggleUppercaseTitle() {
    final next = !state.uppercaseTitle;
    state = state.copyWith(uppercaseTitle: next);
    if (getIt.isRegistered<PreferencesService>()) {
      // Always persist this one: it is a reading/display preference, not a
      // generation option.
      getIt<PreferencesService>().setLastUppercaseTitle(next);
    }
  }

  void toggleKeepStructure() {
    final next = !state.keepStructure;
    state = state.copyWith(keepStructure: next);
    if (getIt.isRegistered<PreferencesService>()) {
      final prefs = getIt<PreferencesService>();
      if (prefs.persistGenerationOptions) {
        prefs.setLastKeepStructure(next);
      }
    }
  }

  void toggleConvertUkTimes() {
    final next = !state.convertUkTimes;
    state = state.copyWith(convertUkTimes: next);
    if (getIt.isRegistered<PreferencesService>()) {
      final prefs = getIt<PreferencesService>();
      if (prefs.persistGenerationOptions) {
        prefs.setLastConvertUkTimes(next);
      }
    }
  }

  void toggleHashtags() {
    state = state.copyWith(showHashtags: !state.showHashtags);
  }

  void toggleSource() {
    state = state.copyWith(showSource: !state.showSource);
  }

  /// Output edit mode (Android `isEditMode` / `FluidEditButton` parity).
  void toggleEditMode() {
    state = state.copyWith(isEditMode: !state.isEditMode);
  }

  /// Persists hand-edited title/body into the current post (undoable).
  void saveEditedPost({String? title, String? body}) {
    final cp = state.curatedPost;
    if (cp == null) return;
    _pushHistory(cp);
    // A hand-authored title becomes the new rewrite anchor; a hand-edited
    // body naturally resets the body-keyed anchor.
    if (title != null) _clearTitleAnchor();
    state = state.copyWith(
      curatedPost: cp.copyWith(title: title, bodyMarkdown: body),
      isEditMode: false,
      titleRewriteNotice: null,
    );
  }

  ValidationResult validateForGenerate(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const ValidationResult.invalid('Please enter news text or a URL.');
    }
    if (trimmed.length > AppConstants.maxInputChars) {
      return const ValidationResult.invalid(
        'Input too long (max 8000 characters). Please shorten or paste a URL.',
      );
    }
    // Offline fallback: provider default model id (Android ModelRegistry parity).
    final settings = ref.read(settingsViewModelProvider);
    final modelId = settings.selectedModel;
    if ((modelId == null || modelId.isEmpty) &&
        settings.selectedProvider.defaultModelId.isEmpty) {
      return ValidationResult.invalid(
        'No model selected for $providerDisplayName. Go to Settings → Model.',
      );
    }
    return const ValidationResult.valid();
  }

  String get providerDisplayName =>
      ref.read(settingsViewModelProvider).selectedProvider.displayName;

  /// Validates [provider] (defaults to the selected one) and returns the key
  /// that was read, so callers can reuse it instead of a second secure-storage
  /// round trip. The caller must pass the *effective* provider when a fallback
  /// hop is in play — validating `selectedProvider` there checks the wrong key.
  Future<ValidationResult> validateApiKey([AiProvider? provider]) async {
    final effective =
        provider ?? ref.read(settingsViewModelProvider).selectedProvider;
    final apiKey = await ref
        .read(settingsViewModelProvider.notifier)
        .getApiKeyForProvider(effective);
    if (apiKey == null || apiKey.isEmpty) {
      return ValidationResult.invalid(
        'API key not configured for ${effective.displayName}. Go to Settings → API Key.',
      );
    }
    return ValidationResult.valid(apiKey: apiKey);
  }

  void _pushHistory(CuratedPost content) {
    final list = List<String>.from(state.historyStack)
      ..add(jsonEncode(content.toJson()));
    if (list.length > 20) list.removeAt(0);
    state = state.copyWith(historyStack: list);
  }

  bool undoLastRefinement() {
    final stack = List<String>.from(state.historyStack);
    if (stack.isEmpty) return false;
    final jsonStr = stack.removeLast();
    CuratedPost? restored;
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      restored = CuratedPost.fromJson(map);
    } catch (_) {
      restored = CuratedPost.fromMarkdownFallback(jsonStr);
    }
    state = state.copyWith(
      historyStack: stack,
      curatedPost: restored,
      status: GenerateState.success,
      titleRewriteNotice: null,
    );
    return true;
  }

  void _addRecentInput(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return;
    final list = List<String>.from(state.recentInputs);
    list.remove(trimmed);
    list.insert(0, trimmed);
    if (list.length > 5) list.removeLast();
    state = state.copyWith(recentInputs: list);
  }

  void setPendingInput(String input) {
    state = state.copyWith(pendingInput: input);
  }

  void clearPendingInput() {
    state = state.copyWith(pendingInput: null);
  }

  /// Remembers the finished post so a "Post Ready" tap still opens it after the
  /// process was recreated (the Riverpod state is gone by then). Best effort:
  /// persistence must never fail a generation that already succeeded.
  Future<void> _persistCompletedPost(CuratedPost post) async {
    if (!getIt.isRegistered<PreferencesService>()) return;
    try {
      await getIt<PreferencesService>().saveLastGeneratedPost(
        json: jsonEncode(post.toJson()),
        markdown: post.rawMarkdown,
      );
    } catch (e) {
      getIt<LogService>().warning(
        'Could not persist the completed post',
        tag: 'Generate',
        details: '$e',
      );
    }
  }

  /// Drops the persisted post when the user discards it, so a notification tap
  /// cannot resurrect content they moved on from.
  Future<void> _clearPersistedPost() async {
    if (!getIt.isRegistered<PreferencesService>()) return;
    try {
      await getIt<PreferencesService>().clearLastGeneratedPost();
    } catch (_) {
      // Best effort — a failed clear only leaves a stale notification payload.
    }
  }

  Future<void> generatePost(
    String input, {
    bool isFromShare = false,
    int shareAttempt = 0,
    int fallbackDepth = 0,
    AiProvider? forceProvider,
    String? forceResearchQuery,

    /// Already-parsed share payload. The share path parses once for dedup and
    /// passes it through so the generation pipeline does not parse again.
    ParsedSharedContent? preparsed,
  }) async {
    final sessionId = ++_generationSessionId;
    final attemptToken = _newAttemptToken(sessionId);
    _pendingTitleRewrite = null;
    _clearTitleAnchor();
    final log = getIt<LogService>();
    // A user-initiated generation takes ownership of the UI: a later replay
    // of the previous share must not be mistaken for a fresh share of it.
    if (!isFromShare) _activeShareInput = null;
    final v = validateForGenerate(input);
    if (!v.isValid) {
      if (sessionId != _generationSessionId) return;
      state = state.copyWith(
        errorMessage: v.message,
        validationMessage: v.message,
        status: GenerateState.error,
      );
      return;
    }
    // Resolve the effective provider once. A silent fallback hop changes the
    // provider, so validating the persisted selection here would check the
    // wrong key.
    var provider =
        forceProvider ?? ref.read(settingsViewModelProvider).selectedProvider;
    final apiCheck = await validateApiKey(provider);
    if (sessionId != _generationSessionId) return;
    if (!apiCheck.isValid) {
      state = state.copyWith(
        errorMessage: apiCheck.message,
        validationMessage: apiCheck.message,
        status: GenerateState.error,
      );
      return;
    }
    String? apiKey = apiCheck.apiKey;

    final trimmedInput = input.trim();
    _lastGenerationInput = trimmedInput;
    _lastGenerationIgnoredLink =
        preparsed != null && preparsed.primaryUrl == null;
    _addRecentInput(trimmedInput);
    state = state.copyWith(
      status: GenerateState.generating,
      generatingStep: GeneratingStep.prompting,
      errorMessage: null,
      validationMessage: null,
      suggestedFallbackProvider: null,
      rateLimitWaitMessage: null,
      twitterExtractionUrl: null,
      pendingInput: trimmedInput,
      isFromShare: isFromShare,
      fallbackNotice: null,
      researchStatus: ResearchStatus.off,
      researchMessage: null,
      researchQuery: null,
      researchSources: const [],
      researchCredits: 0,
      researchDigest: null,
      linkedUrl: '',
      linkedContentStatus: LinkedContentStatus.none,
    );

    // Every state that shows the loading card needs a live watchdog. Arm it
    // before the cooldown pre-flight (which awaits secure storage) instead of
    // after it: a throw or hang there used to leave `generating` with no
    // safety net, i.e. a loading card that never reaches a terminal state.
    _armGenerationWatchdog();
    final stopwatch = Stopwatch()..start();
    // `provider` and `apiKey` are resolved before the watchdog was armed; see
    // the top of generatePost. They stay mutable because the cooldown gate may
    // hop to a healthy fallback.

    try {
      // Inline progress notice for intermediate attempts (not shown to the
      // modal dialog — just the loading card subtitle).
      String? notice;
      if (fallbackDepth > 0) {
        notice = 'Retrying with ${provider.displayName}…';
      } else if (shareAttempt > 0) {
        notice = 'Retrying (attempt ${shareAttempt + 1})…';
      } else if (_isCoolingDown(provider)) {
        // Cooldown-aware start: the selected provider is rate-limited —
        // hop to a healthy fallback instead of a doomed request. When
        // nothing is healthy, surface the wait instead of firing.
        final switched = await _switchToNextHealthyProvider(provider);
        if (sessionId != _generationSessionId) return;
        if (switched != null) {
          provider = switched;
          // The validated key belongs to the original provider. A cooldown
          // hop needs the fallback's own key (already presence-checked by
          // _switchToNextHealthyProvider).
          apiKey = await ref
              .read(settingsViewModelProvider.notifier)
              .getApiKeyForProvider(switched);
          if (sessionId != _generationSessionId) return;
          notice = 'Retrying with ${switched.displayName}…';
        } else {
          final waitMessage = _waitMessageFor(provider);
          _disarmGenerationWatchdog();
          state = state.copyWith(
            errorMessage:
                'Rate limit exceeded for ${provider.displayName}. '
                'Try another provider.'
                '${waitMessage != null ? ' $waitMessage' : ''}',
            suggestedFallbackProvider: _getNextProvider(provider),
            rateLimitWaitMessage: waitMessage,
            status: GenerateState.rateLimited,
            generatingStep: GeneratingStep.idle,
            fallbackNotice: null,
          );
          return;
        }
      }
      if (sessionId != _generationSessionId) return;
      if (notice != null) {
        state = state.copyWith(
          status: GenerateState.generating,
          fallbackNotice: notice,
        );
      }

      final parsed = preparsed ?? SharedContentParser.parse(trimmedInput);
      dynamic contentToCurate = trimmedInput;
      String? sourceUrl;
      String? siteName;
      String? authorDisplayName;
      String? candidateOutlet;
      bool isTwitter = false;
      // Raw first linked payload (before composition), kept so the research
      // stage can plan queries against the fetched content itself.
      String? extractedArticleText;
      String? firstLinkedUrl;
      ExtractedArticle? firstArticle;
      var linkedContentStatus = LinkedContentStatus.none;
      final appendedBlocks = <({String url, String text})>[];
      final userText = parsed.accompanyingText;
      var anyTwitterLinkUrl = '';

      // Distinct detected links (sanitised, primary first), capped at 3.
      final linksToFetch = <String>[
        if (parsed.primaryUrl != null) parsed.primaryUrl!,
        for (final u in parsed.allUrls)
          if (u != parsed.primaryUrl) u,
      ].take(3).toList();

      if (linksToFetch.isNotEmpty) {
        state = state.copyWith(generatingStep: GeneratingStep.scraping);
      }

      var timedOutPureLink = false;
      for (final rawLink in linksToFetch) {
        if (sessionId != _generationSessionId) return;
        var effectiveUrl = rawLink;
        // Short links (t.co/bit.ly/…) resolve *before* tweet/article
        // routing: the destination decides which extractor runs.
        // Best-effort — failures keep the original URL and the ladder
        // follows whatever redirect it can (and re-routes on it).
        if (WebScraperService.isShortUrl(effectiveUrl) &&
            getIt.isRegistered<WebScraperService>()) {
          try {
            final resolved = await getIt<WebScraperService>().resolveShortUrl(
              effectiveUrl,
              cancelToken: attemptToken,
            );
            if (sessionId != _generationSessionId) return;
            effectiveUrl = resolved;
          } catch (_) {
            if (sessionId != _generationSessionId) return;
          }
        }

        final isTwitterLink = TwitterExtractor.isTwitterUrl(effectiveUrl);
        if (isTwitterLink) anyTwitterLinkUrl = effectiveUrl;
        String? payload;
        String? payloadUrl;
        try {
          if (isTwitterLink) {
            TweetContent? tweet = await TwitterExtractor.extractViaFxTwitter(
              effectiveUrl,
            );
            if (sessionId != _generationSessionId) return;
            if (tweet == null || !tweet.isValid) {
              tweet = await TwitterExtractor.extractViaVxTwitter(effectiveUrl);
              if (sessionId != _generationSessionId) return;
            }
            if (tweet != null && tweet.isValid) {
              isTwitter = true;
              authorDisplayName ??= tweet.authorDisplayName;
              candidateOutlet ??= tweet.resolvedCandidateOutlet;
              final enricher = getIt.isRegistered<TwitterArticleEnricher>()
                  ? getIt<TwitterArticleEnricher>()
                  : TwitterArticleEnricher();
              final enrichment = await enricher.enrichFromTweet(
                tweet.text,
                cardUrl: tweet.cardUrl,
                expandedUrls: tweet.expandedUrls,
              );
              if (sessionId != _generationSessionId) return;
              payload = TwitterExtractor.formatForAiPrompt(
                tweet,
                linkedArticleContent: enrichment?.content,
                linkedArticleUrl: enrichment?.url,
              );
              payloadUrl = effectiveUrl;
            } else {
              log.warning(
                'Tweet extraction failed for $effectiveUrl; '
                'linked content unavailable',
              );
            }
          } else {
            final article =
                await WebScraperService.extractArticleFromUrl(effectiveUrl)
                    .timeout(
                      AppConstants.extractionLadderBudget +
                          const Duration(seconds: 5),
                    );
            if (sessionId != _generationSessionId) return;
            if (article.failure == null &&
                article.text.trim().isNotEmpty &&
                article.text.trim() != effectiveUrl) {
              payload = article.text;
              payloadUrl = article.url;
              firstArticle ??= article;
              siteName ??= article.siteName;
              sourceUrl ??= article.url;
            } else {
              log.warning(
                'Linked scrape returned empty/fallback for $effectiveUrl '
                '(${article.failure})',
              );
            }
          }
        } on TimeoutException {
          if (sessionId != _generationSessionId) return;
          log.warning('Linked extraction timed out for $effectiveUrl');
          if (userText.isEmpty) timedOutPureLink = true;
        }
        if (sessionId != _generationSessionId) return;
        if (payload != null && payload.trim().isNotEmpty) {
          appendedBlocks.add((url: payloadUrl ?? effectiveUrl, text: payload));
          extractedArticleText ??= payload;
          firstLinkedUrl ??= payloadUrl ?? effectiveUrl;
          sourceUrl ??= payloadUrl ?? effectiveUrl;
        }
      }

      if (appendedBlocks.isNotEmpty) {
        linkedContentStatus = LinkedContentStatus.appended;
        // Original text verbatim first (the full trimmed input, link and
        // all); extracted linked content is *appended* after it. The
        // appended blocks share the remaining prompt budget — the user's
        // own text is never truncated.
        final base = userText.isNotEmpty ? trimmedInput : '';
        var remaining = AppConstants.maxSourceTextChars - base.length;
        final blocks = <({String url, String text})>[];
        for (final block in appendedBlocks) {
          final header = '\n\n---\nLINKED CONTENT (${block.url}):\n';
          final take = remaining - header.length;
          if (take <= 0) break;
          final text = GenerationPromptManager.truncateAtSentenceBoundary(
            block.text,
            take,
          );
          if (text.isEmpty) continue;
          blocks.add((url: block.url, text: text));
          remaining -= header.length + text.length;
        }
        final composed = ParsedInput.appendLinkedContent(base, blocks);
        contentToCurate = firstArticle != null
            ? firstArticle.copyWith(text: composed)
            : composed;
      } else if (linksToFetch.isNotEmpty) {
        linkedContentStatus = LinkedContentStatus.failed;
        if (userText.isEmpty && timedOutPureLink) {
          throw Exception(
            'URL extraction timed out. Please paste the article text manually.',
          );
        }
        if (userText.isEmpty && anyTwitterLinkUrl.isNotEmpty && !isTwitter) {
          // Pure tweet link with no payload: preserve the previous
          // last-resort Tavily extraction, else the typed failure.
          try {
            final searchRepo = getIt<ISearchRepository>();
            final configured = await searchRepo.isConfigured();
            if (sessionId != _generationSessionId) return;
            if (!configured) {
              throw SourceContentFailure(
                'Could not extract tweet content.',
                url: anyTwitterLinkUrl,
              );
            }
            final extracted = await searchRepo.extractFromUrl(
              anyTwitterLinkUrl,
            );
            if (sessionId != _generationSessionId) return;
            if (extracted.trim().isEmpty) {
              throw SourceContentFailure(
                'Could not extract tweet content.',
                url: anyTwitterLinkUrl,
              );
            }
            extractedArticleText = extracted;
            firstLinkedUrl = anyTwitterLinkUrl;
            sourceUrl = anyTwitterLinkUrl;
            linkedContentStatus = LinkedContentStatus.appended;
            contentToCurate = ParsedInput.appendLinkedContent('', [
              (url: anyTwitterLinkUrl, text: extracted),
            ]);
          } on SourceContentFailure {
            rethrow;
          } catch (_) {
            if (sessionId != _generationSessionId) return;
            throw SourceContentFailure(
              'Could not extract tweet content.',
              url: anyTwitterLinkUrl,
            );
          }
        }
        log.warning(
          'Linked content extraction failed for all links; '
          'using original text only',
        );
      }
      if (sessionId != _generationSessionId) return;
      state = state.copyWith(
        generatingStep: GeneratingStep.prompting,
        linkedUrl: firstLinkedUrl ?? '',
        linkedContentStatus: linkedContentStatus,
      );

      // 2. AI Research Mode Enrichment (strictly opt-in)
      if (state.isResearchModeEnabled) {
        if (sessionId != _generationSessionId) return;
        state = state.copyWith(
          status: GenerateState.researching,
          researchStatus: ResearchStatus.searching,
          researchMessage: 'Searching the web…',
          researchQuery: null,
        );

        final enrichUsecase = getIt<EnrichContextUseCase>();
        final article = contentToCurate is ExtractedArticle
            ? contentToCurate
            : null;
        final textForEnrichment = article?.text ?? contentToCurate.toString();
        final inputIsUrl = linksToFetch.isNotEmpty;
        // Text + fetched link: research composes its own labelled block
        // from the user's words and the raw extracted payload (no double
        // nesting, no re-fetch).
        final isTextWithLink =
            inputIsUrl && userText.isNotEmpty && extractedArticleText != null;
        final intent = isTextWithLink
            ? InputIntent.textWithLink
            : inputIsUrl
            ? InputIntent.url
            : IntentClassifier.classify(textForEnrichment);

        final enrichmentResult = await enrichUsecase.execute(
          isTextWithLink
              ? userText
              : inputIsUrl
              ? (firstLinkedUrl ?? linksToFetch.first)
              : textForEnrichment,
          intent,
          pageTitle: article?.pageTitle,
          description: article?.description,
          preExtractedText: isTextWithLink
              ? extractedArticleText
              : article?.text ?? (inputIsUrl ? textForEnrichment : null),
          linkedUrl: isTextWithLink ? firstLinkedUrl : null,
          cancelToken: attemptToken,
          queryOverride: forceResearchQuery,
        );
        if (sessionId != _generationSessionId) return;

        // Only replace the source text when research actually produced
        // relevant context. Every other status keeps the original input.
        if (enrichmentResult.status == ResearchStatus.ok) {
          if (contentToCurate is ExtractedArticle) {
            contentToCurate = contentToCurate.copyWith(
              text: enrichmentResult.content,
            );
          } else {
            contentToCurate = enrichmentResult.content;
          }
        }

        final sources = enrichmentResult.sources;
        if (sourceUrl == null && sources.isNotEmpty) {
          sourceUrl = sources.first;
        }

        state = state.copyWith(
          searchSources: sources,
          researchStatus: enrichmentResult.status,
          researchMessage: enrichmentResult.message,
          researchQuery: enrichmentResult.query,
          researchSources: enrichmentResult.sourceDetails,
          researchCredits: enrichmentResult.credits,
          researchDigest: enrichmentResult.digest,
          status: GenerateState.generating,
          generatingStep: GeneratingStep.prompting,
        );
      } else {
        if (sessionId != _generationSessionId) return;
        state = state.copyWith(
          searchSources: [],
          researchStatus: ResearchStatus.off,
          researchMessage: null,
          researchQuery: null,
          researchSources: [],
          researchCredits: 0,
          researchDigest: null,
        );
      }

      final settings = ref.read(settingsViewModelProvider);
      final modelId = _resolveModelId(provider, settings);

      // Reuse the key read during validation (or re-read after a cooldown
      // hop). Reading secure storage again here doubled the per-attempt cost.
      if (apiKey == null || apiKey.isEmpty) {
        throw Exception('API key not configured for ${provider.displayName}.');
      }

      if (!state.keepStructure) {
        if (contentToCurate is ExtractedArticle) {
          final article = contentToCurate;
          contentToCurate = ExtractedArticle(
            text: '${article.text}\n\nLENGTH REQUIREMENT: $_lengthInstruction',
            url: article.url,
            domain: article.domain,
            pageTitle: article.pageTitle,
            description: article.description,
            faviconUrl: article.faviconUrl,
            siteName: article.siteName,
          );
        } else {
          contentToCurate =
              '$contentToCurate\n\nLENGTH REQUIREMENT: $_lengthInstruction';
        }
      }
      // Whitespace squeezing and the source-length cap now live in
      // ContentRepository, applied to every provider ahead of time
      // normalisation (so every path gets the same bounded input).

      // API resilience: via pooled IContentRepository + Result fold + timeout
      // aligned with the per-request generation receive window (long posts
      // legitimately take >30s; 30s used to orphan mid-flight generations).
      final repo = ref.read(contentRepositoryProvider);

      final repoResult = await repo
          .generateStructuredPost(
            content: contentToCurate,
            modelId: modelId,
            apiKey: apiKey,
            sourceUrl: sourceUrl,
            provider: provider,
            searchSources: state.searchSources,
            researchDigest: state.researchDigest,
            keepStructure: state.keepStructure,
            convertTimes: state.convertUkTimes,
            isFanModeEnabled: settings.isFanModeEnabled,
            fanClubName: settings.fanClubName,
            length: state.promptLength.name,
            siteName: siteName,
            authorDisplayName: authorDisplayName,
            candidateOutlet: candidateOutlet,
            isTwitter: isTwitter,
            cancelToken: attemptToken,
          )
          .timeout(
            AppConstants.generationReceiveTimeout,
            onTimeout: () {
              if (!attemptToken.isCancelled) {
                attemptToken.cancel('VM receive window expired');
              }
              return throw NetworkFailure(
                'Request timed out after ${AppConstants.generationReceiveTimeout.inSeconds}s',
              );
            },
          );

      if (sessionId != _generationSessionId) {
        // A newer session superseded this attempt (share re-delivery, fallback
        // hop, manual regenerate). The newer session owns the UI state from
        // here on; the usage log above already recorded this attempt's real
        // outcome, so the only correct action is to drop the stale result.
        final currentSessionId = _generationSessionId;
        log.info(
          'Superseded generation attempt $sessionId finished before current session $currentSessionId could apply it',
        );
        return;
      }

      // Handle Result via typed Failure — no string contains
      if (repoResult is ResultError<CuratedPost>) {
        final failure = repoResult.failure;
        stopwatch.stop();
        final requestId = const Uuid().v4();
        _usageService.logUsage(
          UsageLog(
            id: requestId,
            timestamp: DateTime.now(),
            providerId: provider.name,
            modelName: modelId,
            latencyMs: stopwatch.elapsedMilliseconds,
            estimatedTokens: 0,
            isSuccess: false,
            requestId: requestId,
            error: _errorText(failure),
          ),
        );
        log.error('Failed to generate post', error: failure, stackTrace: null);
        final isTransientShareFailure =
            isFromShare &&
            shareAttempt < _maxShareRetries &&
            _canAttemptMore(
              isFromShare: isFromShare,
              shareAttempt: shareAttempt,
              fallbackDepth: fallbackDepth,
            ) &&
            (failure is NetworkFailure);
        if (failure is RateLimitFailure || failure is PaymentRequiredFailure) {
          if (failure is RateLimitFailure) {
            await _recordCooldown(provider, failure.retryDelayMs);
          }
          // Silent auto-fallback: walk the chain to the first healthy
          // provider with a key instead of stopping at the dialog. The hop
          // is volatile (forceProvider) — the user's persisted provider is
          // left untouched.
          if (_canAttemptMore(
            isFromShare: isFromShare,
            shareAttempt: shareAttempt,
            fallbackDepth: fallbackDepth,
          )) {
            final fallback = await _switchToNextHealthyProvider(provider);
            if (fallback != null && sessionId == _generationSessionId) {
              log.info(
                '${provider.displayName} quota exhausted — auto-falling back to ${fallback.displayName}',
              );
              await generatePost(
                trimmedInput,
                isFromShare: isFromShare,
                shareAttempt: shareAttempt,
                fallbackDepth: fallbackDepth + 1,
                forceProvider: fallback,
                forceResearchQuery: forceResearchQuery,
                preparsed: parsed,
              );
              return;
            }
          }
          // Chain exhausted → last-resort dialog state. A superseded
          // attempt must not disarm the newer session's watchdog.
          if (sessionId != _generationSessionId) return;
          final waitMessage = failure is RateLimitFailure
              ? failure.waitTimeMessage
              : null;
          _disarmGenerationWatchdog();
          state = state.copyWith(
            errorMessage:
                'Rate limit exceeded for ${provider.displayName}. Try another provider.${waitMessage != null ? ' $waitMessage' : ''}',
            suggestedFallbackProvider: _getNextProvider(provider),
            rateLimitWaitMessage: waitMessage,
            status: GenerateState.rateLimited,
            generatingStep: GeneratingStep.idle,
            fallbackNotice: null,
          );
        } else if (isTransientShareFailure) {
          // Share-initiated transient failure: auto-retry in the background.
          await Future.delayed(
            Duration(
              milliseconds:
                  _shareRetryDelaysMs[shareAttempt.clamp(
                    0,
                    _shareRetryDelaysMs.length - 1,
                  )],
            ),
          );
          if (sessionId != _generationSessionId) return;
          await generatePost(
            input,
            isFromShare: true,
            shareAttempt: shareAttempt + 1,
            fallbackDepth: fallbackDepth,
            // Retry the same provider (a transient network failure doesn't
            // imply a provider choice change); preserve any cooldown hop.
            forceProvider: provider,
            forceResearchQuery: forceResearchQuery,
            preparsed: parsed,
          );
          return;
        } else if (failure is AuthFailure) {
          state = state.copyWith(
            errorMessage:
                'Authentication failed for ${provider.displayName}. Check your API key in Settings.',
            status: GenerateState.error,
            generatingStep: GeneratingStep.idle,
            fallbackNotice: null,
          );
        } else if (failure is NetworkFailure) {
          state = state.copyWith(
            errorMessage:
                'Network error. Please check your connection and try again.',
            status: GenerateState.error,
            generatingStep: GeneratingStep.idle,
            fallbackNotice: null,
          );
        } else {
          final msg = failure.message.length > 220
              ? '${failure.message.substring(0, 220)}...'
              : failure.message;
          state = state.copyWith(
            errorMessage: msg,
            status: GenerateState.error,
            generatingStep: GeneratingStep.idle,
            fallbackNotice: null,
          );
        }
        if (_isBackgrounded) {
          await _notifier.notifyComplete(
            title: 'Generation Failed',
            body: 'There was an error generating your post.',
            id: NotificationService.failedNotificationId,
          );
        }
        return;
      }

      var curated = (repoResult as ResultSuccess<CuratedPost>).data;

      // The RPM window has moved on — let the next request through.
      _guard.clearOnSuccess(provider);

      final defaultTags = ref.read(settingsViewModelProvider).defaultHashtags;
      if (defaultTags.isNotEmpty) {
        final tags = defaultTags
            .split(RegExp(r'\s+'))
            .map((e) => e.replaceAll('#', '').trim())
            .where((e) => e.isNotEmpty)
            .toList();
        curated = curated.copyWith(hashtags: tags);
      }

      stopwatch.stop();
      final requestId = const Uuid().v4();
      int estimatedTokens = ((input.length + (curated.rawMarkdown.length)) / 4)
          .round();
      // Side-channel: use real total_tokens if captured
      final tokenSnapshot = _consumeSideChannelTokens();
      if (tokenSnapshot.total != null && tokenSnapshot.total! > 0) {
        estimatedTokens = tokenSnapshot.total!;
      }
      _usageService.logUsage(
        UsageLog(
          id: requestId,
          timestamp: DateTime.now(),
          providerId: provider.name,
          modelName: modelId,
          latencyMs: stopwatch.elapsedMilliseconds,
          estimatedTokens: estimatedTokens,
          isSuccess: true,
          requestId: requestId,
          promptTokens: tokenSnapshot.prompt,
          completionTokens: tokenSnapshot.completion,
        ),
      );

      log.info(
        'Generated post successfully in ${stopwatch.elapsedMilliseconds}ms',
      );

      if (sessionId != _generationSessionId) return;

      _clearTitleAnchor();
      state = state.copyWith(
        curatedPost: curated,
        status: GenerateState.success,
        generatingStep: GeneratingStep.idle,
        fallbackNotice: null,
        titleRewriteNotice: null,
      );
      _disarmGenerationWatchdog();
      await _persistCompletedPost(curated);

      if (_isBackgrounded) {
        await _notifier.notifyComplete(
          title: 'Post Ready',
          body: 'Your AI-curated social media post has been generated successfully.',
          id: NotificationService.readyNotificationId,
        );
      }
    } catch (e, st) {
      // Never disarm a newer session's watchdog: this attempt's cancellation
      // is what strands the current pipeline without a safety net.
      if (sessionId != _generationSessionId) return;
      _disarmGenerationWatchdog();
      // Only for non-API failures (source content, scrape, timeout before the
      // repository call). Classify once, through the typed failure boundary.
      final failure = mapException(e);
      stopwatch.stop();
      final requestId = const Uuid().v4();
      _usageService.logUsage(
        UsageLog(
          id: requestId,
          timestamp: DateTime.now(),
          providerId: provider.name,
          modelName: ref.read(settingsViewModelProvider).selectedModel,
          latencyMs: stopwatch.elapsedMilliseconds,
          estimatedTokens: 0,
          isSuccess: false,
          requestId: requestId,
          error: _errorText(failure),
        ),
      );

      getIt<LogService>().error(
        'Failed to generate post',
        error: e,
        stackTrace: st,
      );

      // Share-initiated transient failures (flaky source extraction,
      // network gap right after app resume): auto-retry in the background.
      final isTransientException =
          failure is SourceContentFailure || failure is NetworkFailure;
      if (isFromShare &&
          shareAttempt < _maxShareRetries &&
          _canAttemptMore(
            isFromShare: isFromShare,
            shareAttempt: shareAttempt,
            fallbackDepth: fallbackDepth,
          ) &&
          isTransientException) {
        await Future.delayed(
          Duration(
            milliseconds:
                _shareRetryDelaysMs[shareAttempt.clamp(
                  0,
                  _shareRetryDelaysMs.length - 1,
                )],
          ),
        );
        if (sessionId != _generationSessionId) return;
        await generatePost(
          input,
          isFromShare: true,
          shareAttempt: shareAttempt + 1,
          fallbackDepth: fallbackDepth,
          // Retry the same provider (a transient network failure doesn't
          // imply a provider choice change); preserve any cooldown hop.
          forceProvider: provider,
        );
        return;
      }

      if (failure is SourceContentFailure) {
        state = state.copyWith(
          status: GenerateState.error,
          twitterExtractionUrl: failure.url,
          errorMessage:
              'Could not extract tweet content from X. '
              'Please copy the tweet text directly and paste it here.\n\n'
              'Tip: Tap "..." on the tweet → "Copy text"',
          generatingStep: GeneratingStep.idle,
          fallbackNotice: null,
        );
      } else {
        final msg = failure.message.length > 220
            ? '${failure.message.substring(0, 220)}...'
            : failure.message;
        state = state.copyWith(
          errorMessage: msg,
          status: GenerateState.error,
          generatingStep: GeneratingStep.idle,
          fallbackNotice: null,
        );
      }

      if (_isBackgrounded) {
        await _notifier.notifyComplete(
          title: 'Generation Failed',
          body: 'There was an error generating your post.',
          id: NotificationService.failedNotificationId,
        );
      }
    }
  }

  void togglePillSelection(String pillId) {
    final current = Set<String>.from(state.selectedPillIds);
    if (current.contains(pillId)) {
      current.remove(pillId);
    } else {
      current.add(pillId);
    }
    state = state.copyWith(selectedPillIds: current);
  }

  void clearPillSelection() {
    state = state.copyWith(selectedPillIds: const {});
  }

  Future<void> refineContent(
    List<String> instructions, {
    int fallbackDepth = 0,
    AiProvider? forceProvider,
  }) async {
    final cp = state.curatedPost;
    if (cp == null || instructions.isEmpty) return;

    final sessionId = ++_generationSessionId;
    final attemptToken = _newAttemptToken(sessionId);

    _pushHistory(cp);
    state = state.copyWith(
      status: GenerateState.generating,
      generatingStep: GeneratingStep.prompting,
      errorMessage: null,
      validationMessage: null,
      fallbackNotice: null,
    );

    _armGenerationWatchdog();

    final stopwatch = Stopwatch()..start();
    // Volatile fallback target — see _switchToNextHealthyProvider.
    var provider =
        forceProvider ?? ref.read(settingsViewModelProvider).selectedProvider;
    // Declared up front so the catch can still log a pre-flight failure.
    var modelId = _resolveModelId(
      provider,
      ref.read(settingsViewModelProvider),
    );

    try {
      // Pre-flight quota gate — same as generatePost: never burn a request on
      // a provider the guard still has cooling down. Kept inside the try so a
      // throw here lands on a terminal error state instead of stranding the
      // loading card.
      if (_isCoolingDown(provider)) {
        final switched = await _switchToNextHealthyProvider(provider);
        if (sessionId != _generationSessionId) return;
        if (switched != null) {
          provider = switched;
          modelId = _resolveModelId(
            provider,
            ref.read(settingsViewModelProvider),
          );
          state = state.copyWith(
            status: GenerateState.generating,
            generatingStep: GeneratingStep.prompting,
            fallbackNotice: 'Retrying with ${switched.displayName}…',
          );
        } else {
          final waitMessage = _waitMessageFor(provider);
          _disarmGenerationWatchdog();
          state = state.copyWith(
            status: GenerateState.rateLimited,
            generatingStep: GeneratingStep.idle,
            fallbackNotice: null,
            errorMessage:
                'Rate limit exceeded for ${provider.displayName}. '
                'Try another provider.'
                '${waitMessage != null ? ' $waitMessage' : ''}',
            suggestedFallbackProvider: _getNextProvider(provider),
            rateLimitWaitMessage: waitMessage,
          );
          return;
        }
      }

      final settings = ref.read(settingsViewModelProvider);
      modelId = _resolveModelId(provider, settings);
      final apiKey = await ref
          .read(settingsViewModelProvider.notifier)
          .getApiKeyForProvider(provider);
      if (sessionId != _generationSessionId) return;
      if (apiKey == null || apiKey.isEmpty) {
        throw Exception('API key not configured for ${provider.displayName}.');
      }

      // Full refinement pipeline: instructions routed through
      // GenerationPromptManager.buildRefinementPrompt (rephrase /
      // recheck_flow / recheck_wording keys + free-text custom pills).
      final repo = ref.read(contentRepositoryProvider);

      final repoResult = await repo
          .refinePost(
            original: cp,
            refinements: instructions,
            modelId: modelId,
            apiKey: apiKey,
            provider: provider,
            includeSource: state.showSource,
            keepStructure: state.keepStructure,
            convertTimes: state.convertUkTimes,
            // Inherit the user's selected length and fan-mode context so the
            // refinement prompt matches how the original post was generated.
            length: state.promptLength.name,
            isFanModeEnabled: settings.isFanModeEnabled,
            fanClubName: settings.fanClubName,
            researchDigest: state.researchDigest,
            cancelToken: attemptToken,
          )
          .timeout(
            AppConstants.generationReceiveTimeout,
            onTimeout: () {
              if (!attemptToken.isCancelled) {
                attemptToken.cancel('VM receive window expired');
              }
              return throw NetworkFailure(
                'Request timed out after ${AppConstants.generationReceiveTimeout.inSeconds}s',
              );
            },
          );

      if (sessionId != _generationSessionId) return;

      if (repoResult is ResultError<CuratedPost>) {
        throw repoResult.failure;
      }
      final refined = (repoResult as ResultSuccess<CuratedPost>).data;
      _guard.clearOnSuccess(provider);

      var merged = CuratedPost(
        title: refined.title.isEmpty ? cp.title : refined.title,
        bodyMarkdown: refined.bodyMarkdown.isEmpty
            ? cp.bodyMarkdown
            : refined.bodyMarkdown,
        hashtags: refined.hashtags.isEmpty ? cp.hashtags : refined.hashtags,
        source: cp.source,
        rawMarkdown: '',
      );
      merged = CuratedPost.fromJson({
        'title': merged.title,
        'body': merged.bodyMarkdown,
        'hashtags': merged.hashtags,
        'source': merged.source.toJson(),
      });

      stopwatch.stop();
      final requestId = const Uuid().v4();
      final combinedLength = instructions.fold<int>(
        0,
        (sum, i) => sum + i.length,
      );
      int estimatedTokens =
          ((combinedLength +
                      cp.rawMarkdown.length +
                      (merged.rawMarkdown.length)) /
                  4)
              .round();
      final tokenSnapshot = _consumeSideChannelTokens();
      if (tokenSnapshot.total != null && tokenSnapshot.total! > 0) {
        estimatedTokens = tokenSnapshot.total!;
      }
      _usageService.logUsage(
        UsageLog(
          id: requestId,
          timestamp: DateTime.now(),
          providerId: provider.name,
          modelName: modelId,
          latencyMs: stopwatch.elapsedMilliseconds,
          estimatedTokens: estimatedTokens,
          isSuccess: true,
          requestId: requestId,
          promptTokens: tokenSnapshot.prompt,
          completionTokens: tokenSnapshot.completion,
        ),
      );

      getIt<LogService>().info(
        'Refined post successfully in ${stopwatch.elapsedMilliseconds}ms',
      );

      if (sessionId != _generationSessionId) return;

      _clearTitleAnchor();
      state = state.copyWith(
        curatedPost: merged,
        status: GenerateState.success,
        generatingStep: GeneratingStep.idle,
        selectedPillIds: const {},
        fallbackNotice: null,
        titleRewriteNotice: null,
      );
      _disarmGenerationWatchdog();

      if (_isBackgrounded) {
        NotificationService().showGenerationCompleteNotification(
          'Refinement Ready',
          'Your refined social media post is ready.',
        );
      }
    } catch (e, st) {
      // See generatePost: a stale attempt must leave the current watchdog
      // armed so a hung refinement always reaches a terminal state.
      if (sessionId != _generationSessionId) return;
      _disarmGenerationWatchdog();
      stopwatch.stop();
      final requestId = const Uuid().v4();
      _usageService.logUsage(
        UsageLog(
          id: requestId,
          timestamp: DateTime.now(),
          providerId: provider.name,
          modelName: modelId,
          latencyMs: stopwatch.elapsedMilliseconds,
          estimatedTokens: 0,
          isSuccess: false,
          requestId: requestId,
          error: _errorText(e),
        ),
      );

      getIt<LogService>().error(
        'Failed to refine post',
        error: e,
        stackTrace: st,
      );

      if (e is RateLimitFailure || e is PaymentRequiredFailure) {
        if (e is RateLimitFailure) {
          await _recordCooldown(provider, e.retryDelayMs);
        }
        // Silent auto-fallback (same chain as generatePost, volatile).
        if (fallbackDepth < _maxFallbackHops) {
          final fallback = await _switchToNextHealthyProvider(provider);
          if (fallback != null && sessionId == _generationSessionId) {
            getIt<LogService>().info(
              '${provider.displayName} quota exhausted — auto-falling back to ${fallback.displayName}',
            );
            state = state.copyWith(
              status: GenerateState.generating,
              fallbackNotice:
                  '${provider.displayName} rate-limited — retrying with ${fallback.displayName}…',
            );
            await refineContent(
              instructions,
              fallbackDepth: fallbackDepth + 1,
              forceProvider: fallback,
            );
            return;
          }
        }
        if (sessionId != _generationSessionId) return;
        _disarmGenerationWatchdog();
        state = state.copyWith(
          errorMessage:
              'Rate limit exceeded for ${provider.displayName}. ${e is RateLimitFailure ? e.waitTimeMessage : ''}',
          suggestedFallbackProvider: _getNextProvider(provider),
          rateLimitWaitMessage: e is RateLimitFailure
              ? e.waitTimeMessage
              : null,
          status: GenerateState.rateLimited,
          generatingStep: GeneratingStep.idle,
          fallbackNotice: null,
        );
      } else if (e is AuthFailure) {
        state = state.copyWith(
          errorMessage:
              'Authentication failed for ${provider.displayName}. Check your API key in Settings.',
          status: GenerateState.error,
          generatingStep: GeneratingStep.idle,
          fallbackNotice: null,
        );
      } else if (e is NetworkFailure) {
        state = state.copyWith(
          errorMessage:
              'Network error. Please check your connection and try again.',
          status: GenerateState.error,
          generatingStep: GeneratingStep.idle,
          fallbackNotice: null,
        );
      } else {
        final raw = e.toString();
        final clean = raw.startsWith('Exception:')
            ? raw.substring(10).trim()
            : raw;
        final msg = clean.length > 220 ? '${clean.substring(0, 220)}…' : clean;
        state = state.copyWith(
          errorMessage: msg,
          status: GenerateState.error,
          generatingStep: GeneratingStep.idle,
          fallbackNotice: null,
        );
      }

      if (_isBackgrounded) {
        NotificationService().showGenerationCompleteNotification(
          'Refinement Failed',
          'There was an error refining your post.',
        );
      }
      if (state.status != GenerateState.generating) {
        state = state.copyWith(generatingStep: GeneratingStep.idle);
      }
    }
  }

  Future<void> refineSelectedPills(
    Map<String, String> pillInstructionMap,
  ) async {
    final instructions = <String>[];
    for (final id in state.selectedPillIds) {
      final inst = pillInstructionMap[id];
      if (inst != null && inst.isNotEmpty) {
        instructions.add(inst);
      }
    }
    if (instructions.isNotEmpty) {
      await refineContent(instructions);
    }
  }

  /// Tidies a model-returned title: one line, surrounding quotes and
  /// "Title:" labels stripped, capped at 100 chars on a word boundary (the
  /// generation-side cap in `CuratedPost.fromJson`). Pure and static so it is
  /// unit-testable.
  static String cleanTitleRewriteResult(String raw) =>
      TitleRewriteValidator.cleanTitle(raw);

  /// Rewrites **only the title** of the current post, grounded solely in
  /// the main generated content (current title + generated body): the
  /// original source, linked articles and research context are never sent,
  /// and the result is applied with a title-only `copyWith`, so the body,
  /// hashtags and source cannot change. Mirrors [refineContent]'s session
  /// token, watchdog, cooldown pre-flight, volatile fallback and usage
  /// logging; a rate-limited attempt parks [style] in
  /// [_pendingTitleRewrite] so the Rate Limit dialog retries the title
  /// rewrite instead of regenerating the post.
  Future<void> rewriteTitle(
    TitleRewriteStyle style, {
    AiProvider? forceProvider,
    int fallbackDepth = 0,
  }) async {
    final cp = state.curatedPost;
    if (cp == null || cp.bodyMarkdown.trim().isEmpty) return;
    // Internal fallback hops re-enter with a generating state; user taps
    // are disabled in the UI and guarded here for the initial call.
    if (state.isGenerating && forceProvider == null && fallbackDepth == 0) {
      return;
    }

    final sessionId = ++_generationSessionId;
    final attemptToken = _newAttemptToken(sessionId);
    state = state.copyWith(
      status: GenerateState.generating,
      generatingStep: GeneratingStep.prompting,
      errorMessage: null,
      validationMessage: null,
      fallbackNotice: null,
      titleRewriteNotice: null,
    );
    _armGenerationWatchdog();
    final stopwatch = Stopwatch()..start();
    var provider =
        forceProvider ?? ref.read(settingsViewModelProvider).selectedProvider;
    var modelId = _resolveModelId(
      provider,
      ref.read(settingsViewModelProvider),
    );

    try {
      if (_isCoolingDown(provider)) {
        final switched = await _switchToNextHealthyProvider(provider);
        if (sessionId != _generationSessionId) return;
        if (switched != null) {
          provider = switched;
          modelId = _resolveModelId(
            provider,
            ref.read(settingsViewModelProvider),
          );
          state = state.copyWith(
            fallbackNotice: 'Retrying with ${switched.displayName}…',
          );
        } else {
          final waitMessage = _waitMessageFor(provider);
          _disarmGenerationWatchdog();
          _pendingTitleRewrite = style;
          state = state.copyWith(
            status: GenerateState.rateLimited,
            generatingStep: GeneratingStep.idle,
            fallbackNotice: null,
            errorMessage:
                'Rate limit exceeded for ${provider.displayName}. '
                'Try another provider.'
                '${waitMessage != null ? ' $waitMessage' : ''}',
            suggestedFallbackProvider: _getNextProvider(provider),
            rateLimitWaitMessage: waitMessage,
          );
          return;
        }
      }

      final settings = ref.read(settingsViewModelProvider);
      modelId = _resolveModelId(provider, settings);
      final apiKey = await ref
          .read(settingsViewModelProvider.notifier)
          .getApiKeyForProvider(provider);
      if (sessionId != _generationSessionId) return;
      if (apiKey == null || apiKey.isEmpty) {
        throw Exception('API key not configured for ${provider.displayName}.');
      }

      // Every style tap anchors on the original generated title, grounded in
      // the generated body, so repeated taps never compound awkward wording.
      final anchor = _titleAnchorFor(cp);

      Future<String> requestTitle(String instruction) async {
        final repo = ref.read(contentRepositoryProvider);
        final repoResult = await repo
            .rewriteField(
              text: anchor,
              fieldName: 'title',
              modelId: modelId,
              apiKey: apiKey,
              provider: provider,
              // Grounding: generated body only — no source, no linked
              // article, no research digest.
              context: cp.bodyMarkdown,
              instruction: instruction,
              cancelToken: attemptToken,
            )
            .timeout(
              AppConstants.shortGenerationReceiveTimeout,
              onTimeout: () {
                if (!attemptToken.isCancelled) {
                  attemptToken.cancel('VM receive window expired');
                }
                return throw NetworkFailure(
                  'Request timed out after ${AppConstants.shortGenerationReceiveTimeout.inSeconds}s',
                );
              },
            );
        if (sessionId != _generationSessionId) return '';
        if (repoResult is ResultError<String>) {
          throw repoResult.failure;
        }
        return (repoResult as ResultSuccess<String>).data;
      }

      var raw = await requestTitle(style.instruction);
      if (sessionId != _generationSessionId) return;
      var parsed = TitleRewriteValidator.parse(raw);
      String? validationError;
      if (parsed.styleApplied) {
        validationError = TitleRewriteValidator.validate(
          style: style,
          title: parsed.title,
          body: cp.bodyMarkdown,
        );
        if (validationError != null) {
          // One correction retry with the concrete validation failure.
          final correction =
              '${style.instruction}\n\n'
              'CORRECTION: Your previous reply was rejected because '
              '$validationError. Fix that problem so the title is valid, '
              'natural and grounded in the post content. If this style cannot '
              'be applied naturally and truthfully, set "style_applied" to '
              'false and return a clear, grounded title without the forced '
              'style.';
          raw = await requestTitle(correction);
          if (sessionId != _generationSessionId) return;
          parsed = TitleRewriteValidator.parse(raw);
          if (parsed.styleApplied) {
            validationError = TitleRewriteValidator.validate(
              style: style,
              title: parsed.title,
              body: cp.bodyMarkdown,
            );
          }
        }
      }

      final String rewritten;
      String? notice;
      if (!parsed.styleApplied) {
        // Model explicitly declined the style: use its grounded alternative
        // when valid, otherwise keep the original title.
        final alternative = parsed.title;
        final alternativeValid =
            alternative.isNotEmpty &&
            TitleRewriteValidator.validate(
                  style: TitleRewriteStyle.engaging,
                  title: alternative,
                  body: cp.bodyMarkdown,
                ) ==
                null;
        rewritten = alternativeValid ? alternative : anchor;
        notice =
            "Couldn't make a natural ${style.label.toLowerCase()} title — "
            'used a clear, grounded title instead.';
      } else if (validationError != null || parsed.title.isEmpty) {
        rewritten = anchor;
        notice =
            "Couldn't make a natural ${style.label.toLowerCase()} title — "
            'kept the original title instead.';
      } else {
        rewritten = parsed.title;
      }
      if (rewritten.isEmpty) {
        throw Exception('The AI returned an empty title. Try again.');
      }
      _guard.clearOnSuccess(provider);
      stopwatch.stop();

      final tokenSnapshot = _consumeSideChannelTokens();
      var estimatedTokens =
          ((anchor.length + cp.bodyMarkdown.length + rewritten.length) / 4)
              .round();
      if (tokenSnapshot.total != null && tokenSnapshot.total! > 0) {
        estimatedTokens = tokenSnapshot.total!;
      }
      _usageService.logUsage(
        UsageLog(
          id: const Uuid().v4(),
          timestamp: DateTime.now(),
          providerId: provider.name,
          modelName: modelId,
          latencyMs: stopwatch.elapsedMilliseconds,
          estimatedTokens: estimatedTokens,
          isSuccess: true,
          promptTokens: tokenSnapshot.prompt,
          completionTokens: tokenSnapshot.completion,
        ),
      );

      if (rewritten != cp.title) _pushHistory(cp);
      _pendingTitleRewrite = null;
      state = state.copyWith(
        curatedPost: cp.copyWith(title: rewritten),
        status: GenerateState.success,
        generatingStep: GeneratingStep.idle,
        fallbackNotice: null,
        titleRewriteNotice: notice,
      );
      _disarmGenerationWatchdog();

      if (_isBackgrounded) {
        NotificationService().showGenerationCompleteNotification(
          'Title Updated',
          'Your rewritten title is ready.',
        );
      }
    } catch (e, st) {
      if (sessionId != _generationSessionId) return;
      _disarmGenerationWatchdog();
      stopwatch.stop();
      _usageService.logUsage(
        UsageLog(
          id: const Uuid().v4(),
          timestamp: DateTime.now(),
          providerId: provider.name,
          modelName: modelId,
          latencyMs: stopwatch.elapsedMilliseconds,
          estimatedTokens: 0,
          isSuccess: false,
          error: _errorText(e),
        ),
      );
      getIt<LogService>().error(
        'Failed to rewrite title',
        error: e,
        stackTrace: st,
      );

      if (e is RateLimitFailure || e is PaymentRequiredFailure) {
        if (e is RateLimitFailure) {
          await _recordCooldown(provider, e.retryDelayMs);
        }
        if (fallbackDepth < _maxFallbackHops) {
          final fallback = await _switchToNextHealthyProvider(provider);
          if (fallback != null && sessionId == _generationSessionId) {
            state = state.copyWith(
              status: GenerateState.generating,
              fallbackNotice:
                  '${provider.displayName} rate-limited — retrying with ${fallback.displayName}…',
            );
            await rewriteTitle(
              style,
              forceProvider: fallback,
              fallbackDepth: fallbackDepth + 1,
            );
            return;
          }
        }
        if (sessionId != _generationSessionId) return;
        _pendingTitleRewrite = style;
        state = state.copyWith(
          status: GenerateState.rateLimited,
          generatingStep: GeneratingStep.idle,
          fallbackNotice: null,
          errorMessage:
              'Rate limit exceeded for ${provider.displayName}. ${e is RateLimitFailure ? e.waitTimeMessage : ''}',
          suggestedFallbackProvider: _getNextProvider(provider),
          rateLimitWaitMessage: e is RateLimitFailure
              ? e.waitTimeMessage
              : null,
        );
        return;
      }

      _pendingTitleRewrite = null;
      final String message;
      if (e is AuthFailure) {
        message =
            'Authentication failed for ${provider.displayName}. Check your API key in Settings.';
      } else if (e is NetworkFailure) {
        message = 'Network error. Please check your connection and try again.';
      } else {
        final raw = _errorText(e) ?? e.toString();
        message = raw.length > 220 ? '${raw.substring(0, 220)}…' : raw;
      }
      state = state.copyWith(
        status: GenerateState.error,
        generatingStep: GeneratingStep.idle,
        fallbackNotice: null,
        errorMessage: message,
      );
    }
  }

  Future<void> handleExternalSharedInput(String rawInput) async {
    final parsed = SharedContentParser.parse(rawInput);
    final effectiveText = parsed.displayInput;
    final shareKey = ShareIntentService.normalizeDedupKey(rawInput);

    // Android can deliver the same share more than once (stream bounce after
    // the service's dedup window or with differing tracking parameters).
    // Starting a second session here would bump the session id, cancel the
    // first attempt's token and leave the UI on the loading card.
    if (_activeShareInput == shareKey) {
      final status = state.status;
      if (status == GenerateState.generating ||
          status == GenerateState.researching) {
        getIt<LogService>().info(
          'Ignoring duplicate share while its generation is in flight',
        );
        return;
      }
      // A replay arriving after the post was generated must not throw that
      // finished post away: the usage row already records the real result,
      // and re-generating would only show a fresh loading card with the same
      // content. Explicit "Regenerate" / a new entry remain available.
      if (status == GenerateState.success && state.curatedPost != null) {
        getIt<LogService>().info(
          'Ignoring replay of a share whose post is already generated',
        );
        return;
      }
    }
    _activeShareInput = shareKey;

    // generatePost() bumps the session itself (and re-cancels the previous
    // token) on entry. Bumping here as well made stale-attempt logs off by one.

    state = state.copyWith(
      status: GenerateState.idle,
      generatingStep: GeneratingStep.idle,
      curatedPost: null,
      errorMessage: null,
      validationMessage: null,
      suggestedFallbackProvider: null,
      rateLimitWaitMessage: null,
      twitterExtractionUrl: null,
      isEditMode: false,
      selectedPillIds: const {},
      pendingInput: effectiveText,
      isFromShare: true,
      fallbackNotice: null,
    );

    try {
      await generatePost(effectiveText, isFromShare: true, preparsed: parsed);
    } finally {
      final status = state.status;
      // Keep the key on success: it is what lets a late replay be recognised
      // as a replay instead of wiping the finished post. Every other settled
      // state releases it so a deliberate re-share can start cleanly.
      if (_activeShareInput == shareKey &&
          status != GenerateState.generating &&
          status != GenerateState.researching &&
          status != GenerateState.success) {
        _activeShareInput = null;
      }
    }
  }

  /// User-initiated stop: cancels the in-flight attempt (and the watchdog) and
  /// drops the UI out of the generating state so the loading card can dismiss.
  /// The session bump makes any in-flight pipeline continuation stale, so its
  /// late success/error writes no longer touch the (now idle) state.
  void cancelGeneration() {
    _activeShareInput = null;
    _pendingTitleRewrite = null;
    _clearTitleAnchor();
    _lastGenerationIgnoredLink = false;
    _disarmGenerationWatchdog();
    final token = _attemptCancelToken;
    if (token != null && !token.isCancelled) {
      token.cancel('Generation cancelled by user');
    }
    _generationSessionId++;
    state = state.copyWith(
      status: GenerateState.idle,
      generatingStep: GeneratingStep.idle,
      errorMessage: 'Generation cancelled.',
      validationMessage: null,
      fallbackNotice: null,
      twitterExtractionUrl: null,
      pendingInput: null,
      isEditMode: false,
      selectedPillIds: const {},
      isFromShare: false,
      linkedUrl: '',
      linkedContentStatus: LinkedContentStatus.none,
      titleRewriteNotice: null,
    );
    unawaited(_clearPersistedPost());
  }

  void reset() {
    _activeShareInput = null;
    _pendingTitleRewrite = null;
    _clearTitleAnchor();
    _lastGenerationIgnoredLink = false;
    _generationSessionId++;
    _cancelActiveOcr();
    _disarmGenerationWatchdog();
    final stale = _attemptCancelToken;
    if (stale != null && !stale.isCancelled) {
      stale.cancel('Reset');
    }
    state = state.copyWith(
      status: GenerateState.idle,
      generatingStep: GeneratingStep.idle,
      curatedPost: null,
      errorMessage: null,
      validationMessage: null,
      suggestedFallbackProvider: null,
      rateLimitWaitMessage: null,
      twitterExtractionUrl: null,
      pendingInput: null,
      isEditMode: false,
      selectedPillIds: const {},
      isFromShare: false,
      fallbackNotice: null,
      pendingCardData: null,
      pendingTemplate: null,
      pendingOcrLowConfidenceKeys: const <String>{},
      pendingOcrNotice: null,
      linkedUrl: '',
      linkedContentStatus: LinkedContentStatus.none,
      titleRewriteNotice: null,
    );
    unawaited(_clearPersistedPost());
  }

  /// $0 vision extraction: Auto (cloud chain -> ML Kit) or on-device only.
  ///
  /// Cloud success sets the curated post directly; on-device OCR fills
  /// [pendingInput] and runs the normal text pipeline.
  Future<void> extractTextFromImage(ImageSource source) async {
    final sessionId = ++_generationSessionId;
    await _cancelActiveOcr();
    state = state.copyWith(
      isExtractingImage: true,
      errorMessage: null,
      validationMessage: null,
    );
    final stopwatch = Stopwatch()..start();
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, maxWidth: 1920);
      if (picked == null) {
        if (sessionId != _generationSessionId) return;
        state = state.copyWith(isExtractingImage: false);
        return;
      }
      final rawBytes = await picked.readAsBytes();
      final mimeType = VisionImagePrep.detectMimeType(picked.path);
      final visionMode = getIt.isRegistered<PreferencesService>()
          ? getIt<PreferencesService>().visionMode
          : VisionMode.auto;

      if (AppConstants.enableLocalVlm && visionMode.isLocalVlm) {
        await _extractWithLocalVlm(picked.path, sessionId, stopwatch);
        return;
      }

      if (visionMode.isPpOcr) {
        _activeOcrRequestId = 'scan-$sessionId';
        await _extractWithPpOcr(picked.path, sessionId, stopwatch);
        return;
      }

      if (visionMode == VisionMode.onDeviceOnly) {
        await _extractOnDeviceOnly(picked.path, sessionId, stopwatch);
        return;
      }

      // Auto: cloud $0 chain first, ML Kit offline floor on failure.
      Uint8List bytes;
      try {
        bytes = await VisionImagePrep.downscaleForVision(rawBytes);
      } catch (_) {
        bytes = rawBytes;
      }
      if (getIt.isRegistered<VisionCuratorChain>()) {
        try {
          final chain = getIt<VisionCuratorChain>();
          final visionToken = _newAttemptToken(sessionId);
          final post = await chain
              .extractStructured(
                content: '',
                imageBytes: bytes,
                imageMimeType: mimeType,
                keepStructure: state.keepStructure,
                convertTimes: state.convertUkTimes,
                cancelToken: visionToken,
              )
              .timeout(
                const Duration(seconds: 60),
                onTimeout: () {
                  if (!visionToken.isCancelled) {
                    visionToken.cancel('Vision request timed out');
                  }
                  return throw const NetworkFailure(
                    'Vision request timed out.',
                  );
                },
              );
          if (sessionId != _generationSessionId) return;
          stopwatch.stop();
          _logVisionUsage(stopwatch, true, post.rawMarkdown.length);
          getIt<LogService>().info('Vision extraction succeeded (cloud)');
          _clearTitleAnchor();
          state = state.copyWith(
            curatedPost: post,
            pendingInput: post.bodyMarkdown.isNotEmpty
                ? post.bodyMarkdown
                : post.rawMarkdown,
            status: GenerateState.success,
            isExtractingImage: false,
            titleRewriteNotice: null,
          );
          return;
        } catch (e, st) {
          getIt<LogService>().error(
            'Cloud vision failed, trying on-device',
            error: e,
            stackTrace: st,
          );
          // Fall through to on-device floor unless auth errors with no
          // on-device available (ML Kit always available, so continue).
        }
      }
      await _extractOnDeviceOnly(picked.path, sessionId, stopwatch);
    } catch (e, st) {
      if (sessionId != _generationSessionId) return;
      stopwatch.stop();
      getIt<LogService>().error(
        'Failed to extract text from image',
        error: e,
        stackTrace: st,
      );
      final msg = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
      state = state.copyWith(
        errorMessage: msg.length > 220 ? '${msg.substring(0, 220)}…' : msg,
        status: GenerateState.error,
        isExtractingImage: false,
      );
    }
  }

  /// Cancels the native OCR job (best effort) without touching AI tokens.
  Future<void> _cancelActiveOcr() async {
    final requestId = _activeOcrRequestId;
    _activeOcrRequestId = null;
    if (requestId == null) return;
    if (requestId.startsWith('vlm-')) {
      if (getIt.isRegistered<GemmaVisionExtractor>()) {
        await getIt<GemmaVisionExtractor>().cancel(requestId);
      }
      return;
    }
    if (!getIt.isRegistered<IStructuredVisionExtractor>()) return;
    await getIt<IStructuredVisionExtractor>().cancelStructured(requestId);
  }

  /// Explicit opt-in path: Gemma E2B via LiteRT-LM runs entirely on-device.
  ///
  /// The multi-GB model is installed through [GemmaModelManager] (never in the
  /// APK). The model writes the curated post directly; any failure degrades to
  /// the ML Kit floor so a scan never dead-ends. OCR text is never logged.
  Future<void> _extractWithLocalVlm(
    String imagePath,
    int sessionId,
    Stopwatch stopwatch,
  ) async {
    if (!getIt.isRegistered<GemmaVisionExtractor>() ||
        !getIt.isRegistered<GemmaModelManager>()) {
      throw const VisionException(
        VisionFailureCode.unsupported,
        'On-device AI vision is unavailable on this device.',
      );
    }
    final extractor = getIt<GemmaVisionExtractor>();
    final manager = getIt<GemmaModelManager>();
    final requestId = 'vlm-$sessionId';
    _activeOcrRequestId = requestId;

    try {
      final modelPath = await manager.ensureInstalled();
      if (sessionId != _generationSessionId) return;

      final result = await extractor.extract(
        imagePath: imagePath,
        modelPath: modelPath,
        prompt: GenerationPromptManager.buildLocalVisionExtractionPrompt(
          keepStructure: state.keepStructure,
        ),
        requestId: requestId,
      );
      if (sessionId != _generationSessionId) return;

      var post = await _parseLocalVisionOutput(
        result.text,
        state.keepStructure,
      );
      if (state.convertUkTimes) {
        post = KickoffTimeNormalizer.normalizeCuratedPost(post);
      }
      if (post.bodyMarkdown.trim().isEmpty && post.title.trim().isEmpty) {
        await _extractOnDeviceOnly(imagePath, sessionId, stopwatch);
        return;
      }

      stopwatch.stop();
      _logVisionUsage(stopwatch, true, post.rawMarkdown.length);
      getIt<LogService>().info('Vision extraction succeeded (on-device VLM)');
      _clearTitleAnchor();
      state = state.copyWith(
        curatedPost: post,
        pendingInput: post.bodyMarkdown.isNotEmpty
            ? post.bodyMarkdown
            : post.rawMarkdown,
        status: GenerateState.success,
        isExtractingImage: false,
        titleRewriteNotice: null,
      );
    } on VisionException catch (e) {
      if (sessionId != _generationSessionId) return;
      if (e.isCancellation) {
        state = state.copyWith(isExtractingImage: false);
        return;
      }
      getIt<LogService>().warning(
        'On-device vision failed (${e.code.name}); falling back to ML Kit',
      );
      await _extractOnDeviceOnly(imagePath, sessionId, stopwatch);
    } catch (e, st) {
      if (sessionId != _generationSessionId) return;
      getIt<LogService>().error(
        'On-device vision failed unexpectedly; falling back to ML Kit',
        error: e,
        stackTrace: st,
      );
      await _extractOnDeviceOnly(imagePath, sessionId, stopwatch);
    } finally {
      if (_activeOcrRequestId == requestId) _activeOcrRequestId = null;
    }
  }

  /// Reuses the cloud curators' JSON contract for local model output, with a
  /// markdown fallback so a small model that ignores the schema still yields
  /// a usable caption.
  Future<CuratedPost> _parseLocalVisionOutput(
    String raw,
    bool keepStructure,
  ) async {
    try {
      final decoded = await JsonCleaner.decodeIsolate(raw);
      final post = CuratedPost.fromJson(decoded, keepStructure: keepStructure);
      if (post.bodyMarkdown.trim().isEmpty && post.title.trim().isEmpty) {
        return CuratedPost.fromMarkdownFallback(
          raw,
          keepStructure: keepStructure,
        );
      }
      return post;
    } catch (_) {
      return CuratedPost.fromMarkdownFallback(
        raw,
        keepStructure: keepStructure,
      );
    }
  }

  /// Explicit opt-in path: PP-OCRv6 small → full recognized text into the
  /// normal Generate pipeline (any screenshot can become a caption) plus,
  /// when football stats are present, a normalized CardData draft for Studio
  /// Deck review. OCR values are always editable drafts, never auto-published.
  Future<void> _extractWithPpOcr(
    String imagePath,
    int sessionId,
    Stopwatch stopwatch,
  ) async {
    if (!getIt.isRegistered<IStructuredVisionExtractor>()) {
      throw const LocalOcrException(
        'Local PP-OCR extraction is unavailable on this device.',
        code: 'UNAVAILABLE',
      );
    }
    final extractor = getIt<IStructuredVisionExtractor>();
    final requestId = 'scan-$sessionId';
    var handedToGeneration = false;

    try {
      final result = await extractor.extractStructured(
        imagePath,
        requestId: requestId,
      );
      if (sessionId != _generationSessionId) return;

      // Same normalization as the ML Kit floor so the LLM prompt sees a
      // consistent "[Extracted from screenshot]" block.
      final text = FootballOcrParser.formatForPrompt(
        result.rawText,
        addHeader: true,
      );
      if (text.trim().isEmpty) {
        stopwatch.stop();
        _logVisionUsage(
          stopwatch,
          false,
          0,
          error: 'No readable text found in this image.',
        );
        state = state.copyWith(
          errorMessage: 'No readable text found. Try a clearer screenshot.',
          status: GenerateState.error,
          isExtractingImage: false,
        );
        return;
      }

      // Stats are a bonus: absence must never stop the caption pipeline.
      CardData? cardData;
      CardTemplate? cardTemplate;
      Set<String> lowConfidenceKeys = const <String>{};
      String? notice;
      final candidates = FootballOcrParser.parseStructured(
        result.lines,
        rawText: result.rawText,
      );
      if (!candidates.isEmpty) {
        final mapping = OcrCardMapper.map(candidates);
        final brief = CardBrief(
          headline: candidates.homeTeam.isNotEmpty
              ? '${candidates.homeTeam} vs ${candidates.awayTeam}'
              : candidates.rawText.split('\n').first.trim(),
          subtext: candidates.competition,
          provider: getIt.isRegistered<PreferencesService>()
              ? getIt<PreferencesService>().selectedProvider
              : AiProvider.gemini,
          modelId: '',
        );
        cardData = getIt<CardDataExtractor>().extractCardDataFromOcr(
          json: mapping.json,
          template: mapping.template,
          brief: brief,
        );
        cardTemplate = mapping.template;
        lowConfidenceKeys = mapping.lowConfidenceKeys;
        if (mapping.lowConfidenceKeys.isNotEmpty) {
          notice =
              '${mapping.lowConfidenceKeys.length} field(s) were read with '
              'low confidence — review before publishing.';
        }
      }

      stopwatch.stop();
      _logVisionUsage(stopwatch, true, text.length);
      getIt<LogService>().info(
        'Local OCR complete: chars=${text.length} '
        'stats=${cardData != null} ms=${stopwatch.elapsedMilliseconds}',
      );
      _activeOcrRequestId = null;
      handedToGeneration = true;
      state = state.copyWith(
        pendingCardData: cardData,
        pendingTemplate: cardTemplate,
        pendingOcrLowConfidenceKeys: lowConfidenceKeys,
        pendingOcrNotice: notice,
        pendingInput: text,
        status: GenerateState.idle,
        isExtractingImage: false,
        errorMessage: null,
      );

      // Full text always feeds the normal generation pipeline. generatePost
      // owns a new session id from here on, so no OCR cancellation afterwards.
      await generatePost(text);
    } on LocalOcrException catch (e) {
      if (sessionId != _generationSessionId) return;
      stopwatch.stop();
      state = state.copyWith(
        errorMessage: e.message,
        status: GenerateState.error,
        isExtractingImage: false,
      );
    } finally {
      _activeOcrRequestId = null;
      if (!handedToGeneration && sessionId != _generationSessionId) {
        await extractor.cancelStructured(requestId);
      }
    }
  }

  Future<void> _extractOnDeviceOnly(
    String imagePath,
    int sessionId,
    Stopwatch stopwatch,
  ) async {
    if (!getIt.isRegistered<IVisionExtractor>()) {
      throw Exception('On-device OCR is unavailable.');
    }
    final text = await getIt<IVisionExtractor>().extractText(imagePath);
    if (sessionId != _generationSessionId) return;
    stopwatch.stop();
    if (text.trim().isEmpty) {
      _logVisionUsage(
        stopwatch,
        false,
        0,
        error:
            'No readable text found in this image. '
            'Try a clearer screenshot.',
      );
      state = state.copyWith(
        errorMessage:
            'No readable text found in this image. Try a clearer screenshot.',
        status: GenerateState.error,
        isExtractingImage: false,
      );
      return;
    }
    _logVisionUsage(stopwatch, true, text.length);
    getIt<LogService>().info('Vision extraction succeeded (on-device)');
    state = state.copyWith(
      pendingInput: text,
      isExtractingImage: false,
      status: GenerateState.idle,
    );
    await generatePost(text);
  }

  void _logVisionUsage(
    Stopwatch stopwatch,
    bool success,
    int chars, {
    String? error,
  }) {
    try {
      _usageService.logUsage(
        UsageLog(
          id: const Uuid().v4(),
          timestamp: DateTime.now(),
          providerId: 'vision',
          modelName: 'vision-chain',
          latencyMs: stopwatch.elapsedMilliseconds,
          estimatedTokens: (chars / 4).round(),
          isSuccess: success,
          error: error,
        ),
      );
    } catch (_) {}
  }

  /// Consumes the side channel and returns real token counts when present.
  ({int? total, int? prompt, int? completion}) _consumeSideChannelTokens() {
    try {
      if (getIt.isRegistered<TokenUsageSideChannel>()) {
        return getIt<TokenUsageSideChannel>().consume() ??
            (total: null, prompt: null, completion: null);
      }
    } catch (_) {}
    return (total: null, prompt: null, completion: null);
  }

  /// Short single-line description of a failure for [UsageLog.error].
  static String? _errorText(Object? error) {
    if (error == null) return null;
    final raw = error is Failure ? error.message : error.toString();
    final text = raw.replaceAll('\n', ' ').trim();
    if (text.isEmpty) return null;
    return text.length > 200 ? '${text.substring(0, 197)}...' : text;
  }
}
