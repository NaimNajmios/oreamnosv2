import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/core/repositories/content_repository.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/curator_factory.dart';
import 'package:oreamnos/data/services/curators/gemini_curator.dart';
import 'package:oreamnos/data/services/curators/openai_compatible_curator.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/ui/features/generate/view_models/generate_view_model.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

class _CountingPrefs extends PreferencesService {
  _CountingPrefs({required super.prefs, required super.secureStorage});

  int keyReads = 0;

  @override
  Future<String?> getApiKey(AiProvider provider) async {
    keyReads++;
    return super.getApiKey(provider);
  }
}

class _GatedRepository implements IContentRepository {
  final Completer<Result<CuratedPost>> gate = Completer();
  int callCount = 0;
  AiProvider? lastProvider;
  String? lastContent;

  @override
  Future<Result<CuratedPost>> generateStructuredPost({
    required dynamic content,
    required String modelId,
    required String apiKey,
    String? sourceUrl,
    required AiProvider provider,
    List<String> searchSources = const [],
    String? researchDigest,
    bool keepStructure = false,
    bool convertTimes = true,
    bool isFanModeEnabled = false,
    String fanClubName = '',
    String length = 'medium',
    String? siteName,
    String? authorDisplayName,
    String? candidateOutlet,
    bool isTwitter = false,
    Uint8List? imageBytes,
    String? imageMimeType,
    CancelToken? cancelToken,
  }) async {
    callCount++;
    lastProvider = provider;
    lastContent = content.toString();
    return gate.future;
  }

  @override
  Future<Result<CuratedPost>> refinePost({
    required CuratedPost original,
    required List<String> refinements,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    bool includeSource = true,
    bool keepStructure = false,
    bool convertTimes = true,
    String length = 'medium',
    bool isFanModeEnabled = false,
    String fanClubName = '',
    String? researchDigest,
    CancelToken? cancelToken,
  }) async {
    callCount++;
    return gate.future;
  }

  @override
  Future<Result<String>> generatePost({
    required String contentOrUrl,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    required String tone,
    required String defaultHashtags,
  }) async => const ResultSuccess('plain');

  @override
  Future<Result<String>> rewriteField({
    required String text,
    required String fieldName,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    String? context,
    String? instruction,
    CancelToken? cancelToken,
  }) async => const ResultSuccess('rewritten');
}

CuratedPost _post(String title) => CuratedPost(
  title: title,
  bodyMarkdown: 'Body',
  hashtags: const [],
  source: const SourceAttribution(label: 'source'),
  rawMarkdown: 'Raw',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 1 — generation pipeline', () {
    late ProviderContainer container;
    late _CountingPrefs prefs;
    late _GatedRepository repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final shared = await SharedPreferences.getInstance();
      prefs = _CountingPrefs(
        prefs: shared,
        secureStorage: const FlutterSecureStorage(),
      );
      await prefs.setApiKey(AiProvider.gemini, 'gemini-key');
      await prefs.setApiKey(AiProvider.groq, 'groq-key');
      await prefs.setSelectedModel(AiProvider.gemini, 'gemini-2.0-flash');
      await prefs.setSelectedModel(AiProvider.groq, 'groq-model');

      await getIt.reset();
      await configureDependencies();
      getIt.allowReassignment = true;
      getIt.registerLazySingleton<PreferencesService>(() => prefs);
      getIt.registerLazySingleton<UsageService>(() => UsageService(shared));
      getIt.registerLazySingleton<LogService>(() => LogService(shared));

      repo = _GatedRepository();
      container = ProviderContainer(
        overrides: [contentRepositoryProvider.overrideWithValue(repo)],
      );
      final settings = container.read(settingsViewModelProvider.notifier);
      await settings.setSelectedProvider(AiProvider.gemini);
      await settings.setSelectedModel('gemini-2.0-flash');
    });

    tearDown(() {
      container.dispose();
      GenerateViewModel.generationWatchdogTimeout = const Duration(
        seconds: 150,
      );
    });

    test(
      'watchdog terminal state cannot be overwritten by a late result',
      () async {
        GenerateViewModel.generationWatchdogTimeout = const Duration(
          milliseconds: 50,
        );
        final vm = container.read(generateViewModelProvider.notifier);
        final generation = vm.generatePost('plain text news');

        await Future<void>.delayed(const Duration(milliseconds: 150));

        final watchdogState = container.read(generateViewModelProvider);
        expect(watchdogState.status, GenerateState.error);
        expect(
          watchdogState.errorMessage,
          contains('did not complete in time'),
        );

        if (!repo.gate.isCompleted) {
          repo.gate.complete(ResultSuccess(_post('Late')));
        }
        await generation;

        final finalState = container.read(generateViewModelProvider);
        expect(finalState.status, GenerateState.error);
        expect(finalState.curatedPost, isNull);
        expect(finalState.generatingStep, GeneratingStep.idle);
      },
    );

    test(
      'validates the effective provider when a fallback is forced',
      () async {
        await prefs.deleteApiKey(AiProvider.gemini);

        final vm = container.read(generateViewModelProvider.notifier);
        final generation = vm.generatePost(
          'plain text news',
          forceProvider: AiProvider.groq,
        );
        // Complete after the pre-flight key read has happened.
        await Future<void>.delayed(Duration.zero);
        repo.gate.complete(ResultSuccess(_post('OK')));
        await generation;

        final state = container.read(generateViewModelProvider);
        expect(state.status, GenerateState.success);
        expect(repo.lastProvider, AiProvider.groq);
        expect(state.errorMessage, isNull);
      },
    );

    test('reads the API key once per generation attempt', () async {
      final baseline = prefs.keyReads;
      final vm = container.read(generateViewModelProvider.notifier);
      final generation = vm.generatePost('plain text news');
      await Future<void>.delayed(Duration.zero);
      final readsBeforeComplete = prefs.keyReads;
      repo.gate.complete(ResultSuccess(_post('OK')));
      await generation;

      expect(readsBeforeComplete - baseline, 1);
      expect(prefs.keyReads - baseline, 1);
    });

    test('retryWithProvider retries the last input after reset', () async {
      final vm = container.read(generateViewModelProvider.notifier);
      final first = vm.generatePost('remembered news');
      await Future<void>.delayed(Duration.zero);
      repo.gate.complete(ResultSuccess(_post('OK')));
      await first;
      expect(repo.lastContent, contains('remembered news'));

      vm.reset();
      final retry = vm.retryWithProvider(AiProvider.gemini);
      final retryGate = repo.gate;
      await Future<void>.delayed(Duration.zero);
      if (!retryGate.isCompleted) {
        retryGate.complete(ResultSuccess(_post('Retried')));
      }
      await retry;

      expect(repo.callCount, 2);
      expect(
        container.read(generateViewModelProvider).status,
        GenerateState.success,
      );
    });
  });

  group('Phase 1 — pooled curator client', () {
    setUp(() async {
      await getIt.reset();
      await configureDependencies();
    });

    test('curators use the registered ApiClient instead of a new one', () {
      final pooled = getIt<ApiClient>();
      final gemini = CuratorFactory.getCurator(AiProvider.gemini);
      final groq = CuratorFactory.getCurator(AiProvider.groq);

      expect(gemini, isA<GeminiCurator>());
      expect((gemini as GeminiCurator).apiClient, same(pooled));
      expect((groq as OpenAICompatibleCurator).apiClient, same(pooled));
    });
  });
}
