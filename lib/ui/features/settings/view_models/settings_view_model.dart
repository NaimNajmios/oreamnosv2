import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oreamnos/core/di/injection.dart';

import '../../../../data/models/ai_provider.dart';
import '../../../../data/services/daily_usage_service.dart';
import '../../../../data/services/extraction_cache.dart';
import '../../../../data/services/facebook_draft_store.dart';
import '../../../../data/services/facebook_storage_service.dart';
import '../../../../data/services/log_service.dart';
import '../../../../data/services/preferences_service.dart';
import '../../../../data/services/provider_api_service.dart';
import '../../../../data/services/usage_service.dart';
import '../../../../domain/models/app_theme_mode.dart';
import '../../../../domain/models/card_workflow_config.dart';
import '../../../../domain/models/custom_pill.dart';
import '../../../../domain/models/hashtag_group.dart';
import '../../../../domain/models/tavily_search.dart';
import '../../../../domain/models/vision_mode.dart';
import '../../../../domain/repositories/search_repository.dart';
import 'settings_state.dart';

final settingsViewModelProvider =
    NotifierProvider<SettingsNotifier, SettingsState>(() => SettingsNotifier());

class SettingsNotifier extends Notifier<SettingsState> {
  late final PreferencesService _preferencesService;

  @override
  SettingsState build() {
    _preferencesService = getIt<PreferencesService>();
    final initial = _loadPrefsState();
    _loadSecureKeys(initial.selectedProvider);
    return initial;
  }

  /// Every SharedPreferences read is synchronous, so the theme and all
  /// non-secret settings are ready on the very first frame.
  SettingsState _loadPrefsState([SettingsState? base]) {
    final selectedProvider = _preferencesService.selectedProvider;
    return (base ?? const SettingsState()).copyWith(
      isInitialized: true,
      themeMode: _preferencesService.themeMode,
      selectedProvider: selectedProvider,
      selectedModel: _preferencesService.getSelectedModel(selectedProvider),
      lastTestOk: _preferencesService.getLastTestOk(selectedProvider),
      lastTestedAt: _preferencesService.getLastTestedAt(selectedProvider),
      toneMode: _preferencesService.toneMode,
      defaultHashtags: _preferencesService.defaultHashtags,
      hashtagGroups: _preferencesService.hashtagGroups,
      autoAppendHashtags: _preferencesService.autoAppendHashtags,
      customPills: _preferencesService.customPills,
      readingTextSize: _preferencesService.readingTextSize,
      scheduleGapMinutes: _preferencesService.scheduleGapMinutes,
      isFanModeEnabled: _preferencesService.isFanModeEnabled,
      fanClubName: _preferencesService.fanClubName,
      persistGenerationOptions: _preferencesService.persistGenerationOptions,
      visionMode: _preferencesService.visionMode,
      showWidgetSnippet: _preferencesService.showWidgetSnippet,
      useWaybackFallback: _preferencesService.useWaybackFallback,
      cardWorkflow: _preferencesService.cardWorkflowConfig,
    );
  }

  /// Two secure-storage round-trips are async platform calls. Patch just the
  /// key fields when they land — don't hold the theme hostage for them.
  Future<void> _loadSecureKeys(AiProvider selectedProvider) async {
    final keys = await Future.wait([
      _preferencesService.getTavilyApiKey(),
      _preferencesService.getApiKey(selectedProvider),
    ]);
    if (!state.isInitialized) return;
    state = state.copyWith(tavilyApiKey: keys[0], currentApiKey: keys[1]);
  }

  /// Applies [next] immediately, then persists. A failed write restores the
  /// previous state so the UI never claims a setting was saved when it wasn't.
  Future<bool> _optimistic(
    SettingsState next,
    Future<bool> Function() persist,
  ) async {
    final previous = state;
    state = next;
    try {
      if (await persist()) return true;
    } catch (_) {}
    state = previous;
    return false;
  }

  Future<bool> setThemeMode(AppThemeMode mode) {
    if (state.themeMode == mode) return Future.value(true);
    return _optimistic(
      state.copyWith(themeMode: mode),
      () => _preferencesService.setThemeMode(mode),
    );
  }

  Future<void> setSelectedProvider(AiProvider provider) async {
    if (state.selectedProvider == provider) return;
    await _preferencesService.setSelectedProvider(provider);
    final model = _preferencesService.getSelectedModel(provider);
    final key = await _preferencesService.getApiKey(provider);
    final lastTestOk = _preferencesService.getLastTestOk(provider);
    final lastTestedAt = _preferencesService.getLastTestedAt(provider);
    state = state.copyWith(
      selectedProvider: provider,
      selectedModel: model,
      clearModel: model == null,
      currentApiKey: key,
      clearApiKey: key == null,
      lastTestOk: lastTestOk,
      lastTestedAt: lastTestedAt,
      clearLastTest: lastTestOk == null,
    );
  }

  Future<void> setSelectedModel(String modelId) async {
    if (state.selectedModel == modelId) return;
    final provider = state.selectedProvider;
    await _preferencesService.setSelectedModel(provider, modelId);
    // Model change invalidates the verified flag for this provider.
    await _preferencesService.clearLastTestResult(provider);
    state = state.copyWith(selectedModel: modelId, clearLastTest: true);
  }

  Future<void> setApiKey(AiProvider provider, String key) async {
    await _preferencesService.setApiKey(provider, key);
    // Key change invalidates the verified flag for this provider.
    await _preferencesService.clearLastTestResult(provider);
    if (state.selectedProvider == provider) {
      state = state.copyWith(currentApiKey: key, clearLastTest: true);
    }
  }

  /// Removes a provider key and clears its verification state.
  Future<void> clearApiKey(AiProvider provider) async {
    await _preferencesService.deleteApiKey(provider);
    await _preferencesService.clearLastTestResult(provider);
    if (state.selectedProvider == provider) {
      state = state.copyWith(clearApiKey: true, clearLastTest: true);
    }
  }

  Future<void> clearTavilyApiKey() async {
    await _preferencesService.deleteTavilyApiKey();
    state = state.copyWith(clearTavilyKey: true);
  }

  /// Clears a manual model choice so the provider default is used again.
  Future<void> clearSelectedModel() async {
    final provider = state.selectedProvider;
    await _preferencesService.clearSelectedModel(provider);
    await _preferencesService.clearLastTestResult(provider);
    state = state.copyWith(clearModel: true, clearLastTest: true);
  }

  Future<void> setLastTestResult(bool ok) async {
    final at = DateTime.now();
    await _preferencesService.setLastTestResult(state.selectedProvider, ok, at);
    state = state.copyWith(lastTestOk: ok, lastTestedAt: at);
  }

  /// Verifies the active provider with its stored key and persists the result.
  /// Returns false when no key is configured or the request fails.
  Future<bool> testConnection() async {
    final provider = state.selectedProvider;
    final key = await _preferencesService.getApiKey(provider) ?? '';
    if (key.isEmpty) return false;
    bool ok;
    try {
      ok = await getIt<ProviderApiService>().testConnection(provider, key);
    } catch (_) {
      ok = false;
    }
    await setLastTestResult(ok);
    return ok;
  }

  Future<String?> getApiKeyForProvider(AiProvider provider) async {
    return await _preferencesService.getApiKey(provider);
  }

  Future<void> setTavilyApiKey(String key) async {
    await _preferencesService.setTavilyApiKey(key);
    state = state.copyWith(tavilyApiKey: key);
  }

  Future<String?> getTavilyApiKey() async {
    return await _preferencesService.getTavilyApiKey();
  }

  /// Validates a Tavily key without persisting it.
  Future<SearchConnectionResult> testTavilyConnection(String? key) async {
    return getIt<ISearchRepository>().testConnection(apiKey: key);
  }

  Future<bool> setToneMode(String tone) {
    if (state.toneMode == tone) return Future.value(true);
    return _optimistic(
      state.copyWith(toneMode: tone),
      () => _preferencesService.setToneMode(tone),
    );
  }

  Future<void> setDefaultHashtags(String hashtags) async {
    if (state.defaultHashtags == hashtags) return;
    await _preferencesService.setDefaultHashtags(hashtags);
    state = state.copyWith(defaultHashtags: hashtags);
  }

  Future<bool> setAutoAppendHashtags(bool enabled) {
    if (state.autoAppendHashtags == enabled) return Future.value(true);
    return _optimistic(
      state.copyWith(autoAppendHashtags: enabled),
      () => _preferencesService.setAutoAppendHashtags(enabled: enabled),
    );
  }

  Future<void> addCustomPill(CustomPill pill) async {
    final pills = List<CustomPill>.of(state.customPills)..add(pill);
    await _preferencesService.setCustomPills(pills);
    state = state.copyWith(customPills: pills);
  }

  Future<void> removeCustomPill(CustomPill pill) async {
    final pills = List<CustomPill>.of(state.customPills)
      ..removeWhere((p) => p.id == pill.id);
    await _preferencesService.setCustomPills(pills);
    state = state.copyWith(customPills: pills);
  }

  Future<void> reorderCustomPills(int oldIndex, int newIndex) async {
    final pills = List<CustomPill>.of(state.customPills);
    if (oldIndex < 0 || oldIndex >= pills.length) {
      return;
    }
    final item = pills.removeAt(oldIndex);
    final targetIndex = newIndex.clamp(0, pills.length);
    pills.insert(targetIndex, item);
    await _preferencesService.setCustomPills(pills);
    state = state.copyWith(customPills: pills);
  }

  Future<void> addHashtagGroup(HashtagGroup group) async {
    final isFirst = state.hashtagGroups.isEmpty;
    final newGroup = isFirst ? group.copyWith(isDefault: true) : group;
    final groups = List<HashtagGroup>.of(state.hashtagGroups)..add(newGroup);
    await _preferencesService.setHashtagGroups(groups);
    if (newGroup.isDefault) {
      state = state.copyWith(
        hashtagGroups: groups,
        defaultHashtags: newGroup.hashtags,
      );
    } else {
      state = state.copyWith(hashtagGroups: groups);
    }
  }

  Future<void> removeHashtagGroup(HashtagGroup group) async {
    final groups = List<HashtagGroup>.of(state.hashtagGroups)
      ..removeWhere((g) => g.id == group.id);
    String defHashtags = state.defaultHashtags;
    if (group.isDefault && groups.isNotEmpty) {
      final newDefault = groups.first.copyWith(isDefault: true);
      groups[0] = newDefault;
      defHashtags = newDefault.hashtags;
    } else if (group.isDefault) {
      defHashtags = '';
    }
    await _preferencesService.setHashtagGroups(groups);
    state = state.copyWith(hashtagGroups: groups, defaultHashtags: defHashtags);
  }

  Future<void> setDefaultHashtagGroup(String id) async {
    String defHashtags = state.defaultHashtags;
    final groups = state.hashtagGroups.map((g) {
      if (g.id == id) {
        defHashtags = g.hashtags;
        return g.copyWith(isDefault: true);
      }
      return g.copyWith(isDefault: false);
    }).toList();
    await _preferencesService.setHashtagGroups(groups);
    state = state.copyWith(hashtagGroups: groups, defaultHashtags: defHashtags);
  }

  Future<bool> setReadingTextSize(double size) {
    final clamped = size.clamp(12.0, 24.0);
    if (state.readingTextSize == clamped) return Future.value(true);
    return _optimistic(
      state.copyWith(readingTextSize: clamped),
      () => _preferencesService.setReadingTextSize(clamped),
    );
  }

  Future<bool> setScheduleGapMinutes(int minutes) {
    final clamped = minutes.clamp(5, 1440);
    if (state.scheduleGapMinutes == clamped) return Future.value(true);
    return _optimistic(
      state.copyWith(scheduleGapMinutes: clamped),
      () => _preferencesService.setScheduleGapMinutes(clamped),
    );
  }

  Future<bool> setFanModeEnabled(bool enabled) {
    if (state.isFanModeEnabled == enabled) return Future.value(true);
    return _optimistic(
      state.copyWith(isFanModeEnabled: enabled),
      () => _preferencesService.setFanModeEnabled(enabled),
    );
  }

  Future<bool> setFanClubName(String name) {
    if (state.fanClubName == name) return Future.value(true);
    return _optimistic(
      state.copyWith(fanClubName: name),
      () => _preferencesService.setFanClubName(name),
    );
  }

  Future<bool> setPersistGenerationOptions(bool enabled) {
    if (state.persistGenerationOptions == enabled) return Future.value(true);
    return _optimistic(
      state.copyWith(persistGenerationOptions: enabled),
      () => _preferencesService.setPersistGenerationOptions(enabled),
    );
  }

  Future<bool> setVisionMode(VisionMode mode) {
    if (state.visionMode == mode) return Future.value(true);
    return _optimistic(
      state.copyWith(visionMode: mode),
      () => _preferencesService.setVisionMode(mode),
    );
  }

  Future<bool> setShowWidgetSnippet(bool show) {
    if (state.showWidgetSnippet == show) return Future.value(true);
    return _optimistic(
      state.copyWith(showWidgetSnippet: show),
      () => _preferencesService.setShowWidgetSnippet(show),
    );
  }

  /// Opt-in for the Wayback snapshot fallback. Never enabled by default:
  /// it sends the user's URL to archive.org.
  Future<bool> setUseWaybackFallback(bool enabled) {
    if (state.useWaybackFallback == enabled) return Future.value(true);
    return _optimistic(
      state.copyWith(useWaybackFallback: enabled),
      () => _preferencesService.setUseWaybackFallback(enabled),
    );
  }

  /// Persists the whole Generate → Card workflow configuration at once
  /// (the settings dialog edits a draft copy, then saves atomically-ish).
  Future<bool> setCardWorkflowConfig(CardWorkflowConfig config) {
    return _optimistic(
      state.copyWith(cardWorkflow: config),
      () => _preferencesService.setCardWorkflowConfig(config),
    );
  }

  /// Deletes local data: logs, usage history and Facebook drafts/cached
  /// images. Settings and API keys are deliberately untouched.
  Future<void> clearLocalData() async {
    // Sweep first: FacebookStorageService logs diagnostics (via
    // FacebookDiagnostics) into the same log ring, so the log clear below
    // must run after it.
    try {
      await getIt<FacebookStorageService>().sweep();
    } catch (_) {}
    try {
      getIt<LogService>().clear();
    } catch (_) {}
    try {
      await getIt<UsageService>().clearLogs();
    } catch (_) {}
    try {
      if (getIt.isRegistered<DailyUsageService>()) {
        await getIt<DailyUsageService>().clearAll();
      }
    } catch (_) {}
    try {
      await getIt<FacebookDraftStore>().clearAll();
    } catch (_) {}
    try {
      if (getIt.isRegistered<ExtractionCache>()) {
        getIt<ExtractionCache>().clear();
      }
    } catch (_) {}
  }

  /// Snapshot of app settings as stored in shared preferences. API keys
  /// live in secure storage and are not included.
  Future<Map<String, Object?>> exportSettings() =>
      _preferencesService.exportSettings();

  /// Applies an exported settings snapshot (see [exportSettings]) through
  /// the typed setters. Keys with missing or wrongly-typed values are
  /// skipped.
  Future<void> importSettings(Map<String, Object?> exported) =>
      _preferencesService.importSettings(exported);

  /// Re-reads persisted preferences into [state].
  ///
  /// Needed after [importSettings], which writes directly through
  /// [PreferencesService] setters without touching the notifier's state.
  Future<void> refresh() async {
    final next = _loadPrefsState(state);
    state = next;
    await _loadSecureKeys(next.selectedProvider);
  }
}
