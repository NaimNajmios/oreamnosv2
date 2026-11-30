// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// InjectableConfigGenerator
// **************************************************************************

// ignore_for_file: type=lint
// coverage:ignore-file

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:flutter_secure_storage/flutter_secure_storage.dart' as _i558;
import 'package:get_it/get_it.dart' as _i174;
import 'package:injectable/injectable.dart' as _i526;
import 'package:shared_preferences/shared_preferences.dart' as _i460;

import '../../data/repositories/tavily_search_repository.dart' as _i389;
import '../../data/services/card_data_extractor.dart' as _i633;
import '../../data/services/club_profile_store.dart' as _i735;
import '../../data/services/daily_usage_service.dart' as _i267;
import '../../data/services/export_service.dart' as _i496;
import '../../data/services/facebook_comments_service.dart' as _i500;
import '../../data/services/facebook_draft_store.dart' as _i217;
import '../../data/services/facebook_export_service.dart' as _i519;
import '../../data/services/facebook_history_service.dart' as _i278;
import '../../data/services/facebook_insights_service.dart' as _i919;
import '../../data/services/facebook_monetization_service.dart' as _i219;
import '../../data/services/facebook_page_insights_service.dart' as _i36;
import '../../data/services/facebook_page_insights_store.dart' as _i922;
import '../../data/services/facebook_page_service.dart' as _i9;
import '../../data/services/facebook_publisher_service.dart' as _i493;
import '../../data/services/facebook_reminder_service.dart' as _i727;
import '../../data/services/facebook_storage_service.dart' as _i141;
import '../../data/services/facebook_story_composer.dart' as _i282;
import '../../data/services/facebook_workflow_store.dart' as _i703;
import '../../data/services/free_tier_guard.dart' as _i200;
import '../../data/services/gemma_model_manager.dart' as _i753;
import '../../data/services/gemma_vision_extractor.dart' as _i166;
import '../../data/services/generation_notifier.dart' as _i479;
import '../../data/services/groq_query_planner_service.dart' as _i300;
import '../../data/services/home_widget_service.dart' as _i137;
import '../../data/services/local_ocr_extractor.dart' as _i387;
import '../../data/services/local_ocr_model_manager.dart' as _i18;
import '../../data/services/log_service.dart' as _i713;
import '../../data/services/ml_kit_vision_extractor.dart' as _i560;
import '../../data/services/motion_capture_service.dart' as _i858;
import '../../data/services/motion_export_service.dart' as _i380;
import '../../data/services/preferences_service.dart' as _i867;
import '../../data/services/provider_api_service.dart' as _i581;
import '../../data/services/query_planner_quota_guard.dart' as _i970;
import '../../data/services/rate_limit_guard.dart' as _i466;
import '../../data/services/search_diagnostics_service.dart' as _i658;
import '../../data/services/token_usage_side_channel.dart' as _i952;
import '../../data/services/update_service.dart' as _i846;
import '../../data/services/usage_service.dart' as _i1062;
import '../../data/services/vision_curator_chain.dart' as _i652;
import '../../data/services/web_scraper_service.dart' as _i978;
import '../../domain/models/research_context.dart' as _i96;
import '../../domain/repositories/search_repository.dart' as _i475;
import '../../domain/services/enrich_context_usecase.dart' as _i253;
import '../../domain/services/query_planner_ai.dart' as _i559;
import '../../domain/services/vision_extractor.dart' as _i754;
import '../network/api_client.dart' as _i557;
import '../repositories/card_repository.dart' as _i83;
import '../repositories/content_repository.dart' as _i739;
import '../repositories/settings_repository.dart' as _i2;
import 'register_module.dart' as _i291;

extension GetItInjectableX on _i174.GetIt {
  // initializes the registration of main-scope dependencies inside of GetIt
  Future<_i174.GetIt> init({
    String? environment,
    _i526.EnvironmentFilter? environmentFilter,
  }) async {
    final gh = _i526.GetItHelper(this, environment, environmentFilter);
    final registerModule = _$RegisterModule();
    await gh.factoryAsync<_i460.SharedPreferences>(
      () => registerModule.prefs,
      preResolve: true,
    );
    gh.lazySingleton<_i558.FlutterSecureStorage>(
      () => registerModule.secureStorage,
    );
    gh.lazySingleton<_i557.ApiClient>(() => _i557.ApiClient());
    gh.lazySingleton<_i633.CardDataExtractor>(() => _i633.CardDataExtractor());
    gh.lazySingleton<_i496.ExportService>(() => _i496.ExportService());
    gh.lazySingleton<_i727.LocalFacebookReminderScheduler>(
      () => const _i727.LocalFacebookReminderScheduler(),
    );
    gh.lazySingleton<_i282.FacebookStoryComposer>(
      () => _i282.FacebookStoryComposer(),
    );
    gh.lazySingleton<_i166.GemmaVisionExtractor>(
      () => _i166.GemmaVisionExtractor(),
    );
    gh.lazySingleton<_i18.LocalOcrModelManager>(
      () => _i18.LocalOcrModelManager(),
    );
    gh.lazySingleton<_i858.MotionCaptureService>(
      () => _i858.MotionCaptureService(),
    );
    gh.lazySingleton<_i380.MotionExportService>(
      () => _i380.MotionExportService(),
    );
    gh.lazySingleton<_i952.TokenUsageSideChannel>(
      () => _i952.TokenUsageSideChannel(),
    );
    gh.lazySingleton<_i846.UpdateService>(() => _i846.UpdateService());
    gh.lazySingleton<_i96.SearchDiagnosticsRecorder>(
      () => _i658.SearchDiagnosticsService(),
    );
    gh.lazySingleton<_i739.IContentRepository>(() => _i739.ContentRepository());
    gh.lazySingleton<_i867.PreferencesService>(
      () => _i867.PreferencesService(
        prefs: gh<_i460.SharedPreferences>(),
        secureStorage: gh<_i558.FlutterSecureStorage>(),
      ),
    );
    gh.lazySingleton<_i1062.UsageService>(
      () => _i1062.UsageService(
        gh<_i460.SharedPreferences>(),
        gh<_i267.DailyUsageService>(),
      ),
    );
    gh.lazySingleton<_i479.GenerationNotifier>(
      () => const _i479.LocalGenerationNotifier(),
    );
    gh.lazySingleton<_i727.FacebookReminderService>(
      () => _i727.FacebookReminderService(
        gh<_i460.SharedPreferences>(),
        gh<_i727.FacebookReminderScheduler>(),
      ),
    );
    gh.lazySingleton<_i2.ISettingsRepository>(
      () => _i2.SettingsRepository(gh<_i867.PreferencesService>()),
    );
    gh.lazySingleton<_i83.ICardRepository>(
      () => _i83.CardRepository(gh<_i633.CardDataExtractor>()),
    );
    gh.lazySingleton<_i754.IVisionExtractor>(
      () => _i560.MLKitVisionExtractor(),
    );
    gh.lazySingleton<_i735.ClubProfileStore>(
      () => _i735.ClubProfileStore(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i267.DailyUsageService>(
      () => _i267.DailyUsageService(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i217.FacebookDraftStore>(
      () => _i217.FacebookDraftStore(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i278.FacebookHistoryService>(
      () => _i278.FacebookHistoryService(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i922.FacebookPageInsightsStore>(
      () => _i922.FacebookPageInsightsStore(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i703.FacebookWorkflowStore>(
      () => _i703.FacebookWorkflowStore(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i200.FreeTierGuard>(
      () => _i200.FreeTierGuard(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i713.LogService>(
      () => _i713.LogService(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i970.QueryPlannerQuotaGuard>(
      () => _i970.QueryPlannerQuotaGuard(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i466.RateLimitGuard>(
      () => _i466.RateLimitGuard(gh<_i460.SharedPreferences>()),
    );
    gh.lazySingleton<_i519.FacebookExportService>(
      () => _i519.FacebookExportService(
        tempDirectory: gh<_i519.TempDirectoryProvider>(),
      ),
    );
    gh.lazySingleton<_i500.FacebookCommentsService>(
      () => _i500.FacebookCommentsService(gh<_i557.ApiClient>()),
    );
    gh.lazySingleton<_i919.FacebookInsightsService>(
      () => _i919.FacebookInsightsService(gh<_i557.ApiClient>()),
    );
    gh.lazySingleton<_i219.FacebookMonetizationService>(
      () => _i219.FacebookMonetizationService(gh<_i557.ApiClient>()),
    );
    gh.lazySingleton<_i36.FacebookPageInsightsService>(
      () => _i36.FacebookPageInsightsService(gh<_i557.ApiClient>()),
    );
    gh.lazySingleton<_i493.FacebookPublisherService>(
      () => _i493.FacebookPublisherService(gh<_i557.ApiClient>()),
    );
    gh.lazySingleton<_i581.ProviderApiService>(
      () => _i581.ProviderApiService(gh<_i557.ApiClient>()),
    );
    gh.lazySingleton<_i978.WebScraperService>(
      () => _i978.WebScraperService(gh<_i557.ApiClient>()),
    );
    gh.lazySingleton<_i475.ISearchRepository>(
      () => _i389.TavilySearchRepository(
        gh<_i557.ApiClient>(),
        gh<_i867.PreferencesService>(),
      ),
    );
    gh.lazySingleton<_i137.HomeWidgetService>(
      () => _i137.HomeWidgetService(gh<_i713.LogService>()),
    );
    gh.lazySingleton<_i754.IStructuredVisionExtractor>(
      () => _i387.LocalOcrExtractor(
        gh<_i713.LogService>(),
        gh<_i18.LocalOcrModelManager>(),
      ),
    );
    gh.lazySingleton<_i753.GemmaModelManager>(
      () => _i753.GemmaModelManager(
        gh<_i867.PreferencesService>(),
        gh<_i166.GemmaVisionExtractor>(),
      ),
    );
    gh.lazySingleton<_i9.FacebookPageService>(
      () => _i9.FacebookPageService(
        gh<_i557.ApiClient>(),
        gh<_i493.FacebookPublisherService>(),
      ),
    );
    gh.lazySingleton<_i141.FacebookStorageService>(
      () => _i141.FacebookStorageService(
        gh<_i278.FacebookHistoryService>(),
        gh<_i217.FacebookDraftStore>(),
      ),
    );
    gh.lazySingleton<_i652.VisionCuratorChain>(
      () => _i652.VisionCuratorChain(
        gh<_i867.PreferencesService>(),
        gh<_i200.FreeTierGuard>(),
        gh<_i581.ProviderApiService>(),
      ),
    );
    gh.lazySingleton<_i559.QueryPlannerAi>(
      () => _i300.GroqQueryPlannerService(
        gh<_i557.ApiClient>(),
        gh<_i867.PreferencesService>(),
        gh<_i970.QueryPlannerQuotaGuard>(),
      ),
    );
    gh.factory<_i253.EnrichContextUseCase>(
      () => _i253.EnrichContextUseCase(
        gh<_i475.ISearchRepository>(),
        gh<_i978.WebScraperService>(),
        diagnostics: gh<_i96.SearchDiagnosticsRecorder>(),
        queryPlannerAi: gh<_i559.QueryPlannerAi>(),
      ),
    );
    return this;
  }
}

class _$RegisterModule extends _i291.RegisterModule {}
