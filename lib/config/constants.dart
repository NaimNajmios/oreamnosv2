/// App-wide constants ported from the Android Socurate codebase.
abstract final class AppConstants {
  // === App Info ===
  static const String appName = 'Oreamnos';
  static const String appDescription = 'AI Assisted Social Media Curator';

  /// Opt-in on-device generative vision (LiteRT-LM / Gemma). Disabled until
  /// inference stability is confirmed on real devices. Kept as a flag so the
  /// native code can be restored with a one-line flip; PP-OCR and ML Kit are
  /// unaffected by this switch.
  static const bool enableLocalVlm = false;

  /// Privacy policy / terms of service URLs for Settings → Legal. Empty
  /// until the team publishes them; the tiles show a "not set" subtitle.
  static const String privacyPolicyUrl = '';
  static const String termsOfServiceUrl = '';

  // === AI Provider API URLs ===
  static const String geminiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';
  static const String groqBaseUrl = 'https://api.groq.com/openai/v1';
  static const String openRouterBaseUrl = 'https://openrouter.ai/api/v1';
  static const String cerebrasBaseUrl = 'https://api.cerebras.ai/v1';

  // === Tavily Web Research ===
  // Search is strictly opt-in (Generate → Web research toggle). The numbers
  // below bound cost and latency: basic depth is 1 credit, advanced is 2.
  static const String tavilyBaseUrl = 'https://api.tavily.com';
  static const Duration tavilySearchTimeout = Duration(seconds: 30);
  static const Duration tavilyExtractTimeout = Duration(seconds: 45);

  /// Whole research stage budget. Generation has its own 150s watchdog; this
  /// keeps the *search* stage from eating that window when Tavily is slow.
  static const Duration tavilyResearchBudget = Duration(seconds: 25);

  /// Identical queries within this window are served from memory. Live-score
  /// queries opt out (they carry `max_age_hours`).
  static const Duration tavilyCacheTtl = Duration(minutes: 10);
  static const int tavilyCacheMaxEntries = 32;

  /// Minimum Tavily relevance score for a result to reach the prompt.
  static const double tavilyMinScore = 0.45;
  static const double tavilyRelaxedMinScore = 0.30;

  /// Prompt payload caps. The digest is the system-prompt summary; the block
  /// is the full structured context appended to the user input.
  static const int tavilyMaxSources = 4;
  static const int tavilyMaxContextChars = 6000;
  static const int tavilyDigestMaxChars = 1200;

  /// Query length ceiling recommended by Tavily (< 1500 is safe; keep short
  /// so the embedding does not average away the entities).
  static const int tavilyMaxQueryChars = 220;

  // === Web extraction ===
  /// One decode/fetch window per page. The shared retry interceptor is
  /// bypassed for scrapes (`noRetry`), so this is a hard per-stage budget.
  static const Duration extractionFetchTimeout = Duration(seconds: 8);
  static const int maxExtractionBodyBytes = 3 * 1024 * 1024;

  /// Whole-ladder budget (all local stages + one Tavily extract). Callers
  /// must not apply a shorter timeout or the fallback ladder cannot finish.
  static const Duration extractionLadderBudget = Duration(seconds: 30);

  /// Quality gate used by the fallback ladder. Below this, a stage is treated
  /// as a block page/soft 404 and the next stage is tried.
  static const double minExtractionQuality = 0.5;
  static const int minExtractionChars = 200;

  /// In-memory cache shared by the scrape and research steps.
  static const Duration extractionCacheTtl = Duration(minutes: 10);
  static const int extractionCacheMaxEntries = 32;

  // === Groq-backed query planner (optional, strictly inside research) ===
  // One tiny call per generation, pinned to Groq. Keep the model id in ONE
  // place: Groq rotates its catalogue and a retired id must be swappable
  // without touching service code. llama-3.1-8b-instant has far more daily
  // headroom than the 70B model; switch the constant if entity extraction
  // proves too weak on unusual names.
  static const String groqPlannerModelId = 'llama-3.1-8b-instant';
  static const Duration groqPlannerTimeout = Duration(seconds: 5);
  static const int groqPlannerMaxInputChars = 800;
  static const int groqPlannerMaxOutputTokens = 200;

  /// Separate from FreeTierGuard's vision Groq cap (80/day). This counter
  /// only bounds the tiny planner calls, so research cannot eat the vision
  /// budget (or vice versa).
  static const int groqPlannerDailyCap = 40;

  // === Facebook Publishing ===
  // Page publishing goes through the Graph API; the version constant keeps
  // each call pinned in one place (older versions eventually get retired).
  static const String facebookGraphBaseUrl = 'https://graph.facebook.com';
  static const String facebookGraphVersion = 'v23.0';

  // === Network Timeouts ===
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration readTimeout = Duration(seconds: 15);

  // === Retry Configuration ===
  static const int maxRetries = 4;
  static const Duration initialBackoff = Duration(milliseconds: 500);
  static const Duration maxBackoff = Duration(seconds: 60);
  static const double backoffMultiplier = 2.0;

  // === Generation Receive Timeout ===
  // Gemini `generateContent` is non-streaming: the full JSON body only
  // arrives after the server finishes generating, so the pooled 15s
  // receiveTimeout fires mid-generation on long posts/images. Each timed-out
  // attempt was previously retried up to 4× (one tap → up to 5 counted
  // requests) which silently exhausted even generous per-minute quotas.
  // Generation requests override with a generous receive window; short
  // pooling/lookup calls keep the shared BaseOptions timeout.
  static const Duration generationReceiveTimeout = Duration(seconds: 90);
  static const Duration shortGenerationReceiveTimeout = Duration(seconds: 60);

  // === Photo Upload Receive Timeout ===
  // `/{page-id}/photos` is a multipart upload: a ~1MB JPEG on a slow link can
  // exceed the shared 15s receiveTimeout while Facebook still finishes
  // processing the photo. Aborting client-side here is dangerous — Facebook
  // often publishes the photo anyway, and the user's retry then hits the
  // duplicate rejection (code 506). Photo requests override with a generous
  // receive window, mirroring `generationReceiveTimeout` for Gemini.
  static const Duration photoUploadTimeout = Duration(seconds: 60);

  /// Graph writes can take longer than the pooled 15s read window on mobile
  /// networks. Uploads get a larger send + receive window.
  static const Duration facebookWriteTimeout = Duration(seconds: 60);
  static const Duration facebookUploadTimeout = Duration(seconds: 120);

  // === 429 Retry Policy ===
  // 429s get at most one honoring retry, and only when the provider-supplied
  // wait is short. Longer/unknown quota windows propagate immediately so the
  // ViewModel fallback chain can switch provider instead of idling.
  static const int maxRetriesOn429 = 1;
  static const int retry429MaxWaitMs = 10000;

  // === Quota Guard (Gemini squeeze) ===
  // 429 seam for Gemini free tier is RPM (per minute, resets within ~a
  // minute) vs RPD (daily, resets at midnight Pacific). [RateLimitGuard]
  // records a persisted cooldown per provider:
  //  - delays ≤ [guardRpmSuspectThresholdMs] are treated as RPM-window
  //    waits and close in [guardRpmUntilFloorMs]…[guardRpmUntilCapMs];
  //  - longer delays are treated as RPD exhaustion and close until the
  //    real Pacific-midnight reset, never past it (so the next user
  //    request after reset is allowed again).
  static const int guardRpmSuspectThresholdMs = 900000; // 15 min
  static const int guardRpmUntilFloorMs = 5000;
  static const int guardRpmUntilCapMs = 90000;
  static const int guardRpmDefaultCooldownMs = 30000;

  /// `maxOutputTokens`/`max_tokens` per [PromptLength] ('short'/'medium'/'long')
  /// for full-post generation and refinement.
  ///
  /// Sized to the worst case of the length range the system prompt requests
  /// (`lengthRange`: up to 0.3/0.6/0.9 of the source text for
  /// short/medium/long) so the JSON body + title + source fit under the cap
  /// and the post is not cut off mid-content when it hits the cap. Malay
  /// tokenizes poorly, so each cap carries a little headroom above the bare
  /// text size.
  ///
  /// The squeeze trade-off is acknowledged: caps still bound the per-minute
  /// token burn and the 90s receive window still bounds latency;
  /// `JsonCleaner.repairTruncated` remains the pathological-case safety net.
  static const int generationMaxTokensShort = 1000;
  static const int generationMaxTokensMedium = 1800;
  static const int generationMaxTokensLong = 4096;

  static int generationMaxTokensFor(String length) => switch (length) {
    'short' => generationMaxTokensShort,
    'long' => generationMaxTokensLong,
    _ => generationMaxTokensMedium,
  };

  // === Daily Quota Visibility (estimated free-tier RPD) ===
  // Amber warning on the Usage tab when the day's request count crosses
  // this fraction of the model budget.
  static const double dailyQuotaWarnThreshold = 0.8;
  // Conservative default for models not in the DailyUsageService budget
  // table.
  static const int defaultDailyQuota = 500;

  // === Content Generation ===
  static const double minLengthRatio = 0.4;
  static const double maxLengthRatio = 0.6;
  static const double defaultTemperature = 0.7;
  static const int defaultMaxTokens = 2048;

  /// Maximum pasted/generated input length accepted by the Generate screen.
  static const int maxInputChars = 8000;

  /// Upper bound for scraped article text sent to a model. Pastes are capped
  /// by [maxInputChars], but a scrape can be far larger; long inputs inflate
  /// prompt tokens and latency without adding proportional value.
  static const int maxSourceTextChars = 24000;

  /// Ceiling output cap for full post generation/refinement (equals the long
  /// per-length cap). Generation and refinement use the per-length caps
  /// above; this remains the full-post ceiling constant.
  static const int generationMaxTokens = generationMaxTokensLong;

  // === UI ===
  static const int typewriterCharsPerStep = 3;
  static const Duration typewriterDelay = Duration(milliseconds: 1);
  static const Duration staggerDelay = Duration(milliseconds: 30);
  static const Duration colorTransitionDuration = Duration(milliseconds: 200);
  static const int maxSessionHistory = 20;

  // === Storage Keys ===
  static const String keyGeminiApiKey = 'gemini_api_key';
  static const String keyGroqApiKey = 'groq_api_key';
  static const String keyOpenRouterApiKey = 'openrouter_api_key';
  static const String keyCerebrasApiKey = 'cerebras_api_key';
  static const String keyTavilyApiKey = 'tavily_api_key';
  static const String keyUseWaybackFallback = 'use_wayback_fallback';
  static const String keySelectedProvider = 'selected_provider';
  static const String keySelectedModel = 'selected_model';
  static const String keyLastTestOkPrefix = 'last_test_ok_';
  static const String keyLastTestedAtPrefix = 'last_tested_at_';
  static const String keyToneMode = 'tone_mode';
  static const String keyThemeMode = 'theme_mode';
  static const String keyDefaultHashtags = 'default_hashtags';
  static const String keyAutoAppendHashtags = 'auto_append_hashtags';
  static const String keyReadingTextSize = 'reading_text_size';
  static const String keyScheduleGapMinutes = 'schedule_gap_minutes';

  /// Default gap between posts for the schedule sheet's next-slot
  /// suggestion (1 hour). See `NextPostSlot`.
  static const int scheduleGapDefaultMinutes = 60;
  static const String keyPersistGenerationOptions =
      'persist_generation_options';
  static const String keyLastPromptLength = 'last_prompt_length';
  static const String keyLastIsResearchMode = 'last_is_research_mode';
  static const String keyLastKeepStructure = 'last_keep_structure';
  static const String keyLastConvertUkTimes = 'last_convert_uk_times';
  static const String keyLastUppercaseTitle = 'last_uppercase_title';

  /// Last completed generation, kept so the "Post Ready" notification can open
  /// the post after the process was recreated (in-memory state is gone by
  /// then). Written on success, cleared on every terminal failure/reset.
  static const String keyBgLastGeneratedJson = 'bg_last_generated_json';
  static const String keyBgLastGeneratedMarkdown = 'bg_last_generated_markdown';

  static const String keyUsageRangeDays = 'usage_range_days';
  static const String keyUsageProviderFilter = 'usage_provider_filter';

  /// Adjustable `UsageService` history ring size (Google-era parity era was
  /// 50; the app keeps a richer history now).
  static const String keyUsageLogMaxSize = 'usage_log_max_size';
  static const int usageLogDefaultMaxSize = 500;
  static const int usageLogMinSize = 50;
  static const int usageLogMaxSize = 2000;

  // === Home-screen widget ===
  // Default off: the home screen is a shared surface and the caption is the
  // most sensitive field in the widget payload.
  static const String keyShowWidgetSnippet = 'show_widget_snippet';

  /// Manually bumped alongside `pubspec.yaml`; keeps diagnostics export
  /// informative without adding a `package_info_plus` dependency.
  static const String appVersionLabel = '1.3.0+4';

  // === Facebook Publishing (secure + prefs) ===
  static const String keyFacebookPageToken = 'facebook_page_token';
  static const String keyFacebookPageId = 'facebook_page_id';
  static const String keyFacebookPageName = 'facebook_page_name';
  static const String keyFacebookPagePicture = 'facebook_page_picture';
  static const String keyFacebookPages = 'facebook_pages';
  static const String keyFacebookActivePage = 'facebook_active_page';
  static const String keyFacebookHistory = 'facebook_publish_history';
  static const String keyFacebookDraft = 'facebook_compose_draft';
  static const String keyFacebookDrafts = 'facebook_drafts';
  static const String keyFacebookActiveDraft = 'facebook_active_draft';
  static const String keyFacebookLastSweep = 'facebook_last_sweep';
  static const String keyFacebookLastReconcile = 'facebook_last_reconcile';
  static const String keyFacebookWorkflows = 'facebook_workflows';
  static const String keyFacebookPageInsights = 'facebook_page_insights';
  static const String keyFacebookPerformanceDays = 'facebook_performance_days';
  static const String keyFacebookMonetizationEnabled =
      'facebook_monetization_enabled';
  static const String keyFacebookMonetizationUnavailableUntil =
      'facebook_monetization_unavailable_until_ms';
  static const String keyFacebookRemindersEnabled =
      'facebook_reminders_enabled';
  static const String keyFacebookReminderIds = 'facebook_reminder_ids';
  static const String keyFacebookDefaultWorkflowPrefix =
      'facebook_default_workflow_';

  /// Per-Page token key. Only derived Page tokens ever use this shape.
  static String facebookPageTokenKey(String pageId) =>
      'facebook_page_token_$pageId';

  /// Per-Page granted scope names (JSON string), captured via
  /// `GET /me/permissions` during connect. Only names, never tokens.
  static const String keyFacebookGrantedScopesPrefix =
      'facebook_granted_scopes_';

  // === Update check ===
  static const String keyUpdateLastCheck = 'update_last_check_ms';
  static const String keyUpdateSkippedTag = 'update_skipped_tag';
}
