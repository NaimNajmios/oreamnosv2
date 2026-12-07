import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/repositories/content_repository.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/generation_notifier.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/notification_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/ui/features/generate/view_models/generate_view_model.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

/// Script-driven repository: queue an outcome, or fall through to a success.
class _MockContentRepository implements IContentRepository {
  final List<Result<CuratedPost>> _script = [];

  void queue(Result<CuratedPost> result) => _script.add(result);

  Result<CuratedPost> _next() {
    if (_script.isNotEmpty) return _script.removeAt(0);
    return const ResultSuccess(
      CuratedPost(
        title: 'Test Headline',
        bodyMarkdown: 'Test Body Markdown',
        hashtags: ['TestHashtag'],
        source: SourceAttribution(label: 'source'),
        rawMarkdown: 'Test Raw Markdown',
      ),
    );
  }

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
    return _next();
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
    return _next();
  }

  @override
  Future<Result<String>> generatePost({
    required String contentOrUrl,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    required String tone,
    required String defaultHashtags,
  }) async {
    return const ResultSuccess('Plain text');
  }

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
  }) async {
    return const ResultSuccess('Rewritten');
  }
}

class _FakeGenerationNotifier implements GenerationNotifier {
  final List<({String title, String body, int id})> calls = [];

  @override
  Future<void> notifyComplete({
    required String title,
    required String body,
    int id = NotificationService.readyNotificationId,
  }) async {
    calls.add((title: title, body: body, id: id));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Background completion', () {
    late ProviderContainer container;
    late GenerateViewModel vm;
    late PreferencesService prefs;
    late _MockContentRepository repo;
    late _FakeGenerationNotifier notifier;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final sharedPrefs = await SharedPreferences.getInstance();
      prefs = PreferencesService(
        prefs: sharedPrefs,
        secureStorage: const FlutterSecureStorage(),
      );
      await prefs.setApiKey(AiProvider.gemini, 'fake-gemini-key');
      await prefs.setSelectedModel(AiProvider.gemini, 'gemini-2.0-flash');

      await getIt.reset();
      await configureDependencies();
      getIt.allowReassignment = true;
      getIt.registerLazySingleton<PreferencesService>(() => prefs);
      getIt.registerLazySingleton<UsageService>(
        () => UsageService(sharedPrefs),
      );
      getIt.registerLazySingleton<LogService>(() => LogService(sharedPrefs));

      notifier = _FakeGenerationNotifier();
      getIt.registerLazySingleton<GenerationNotifier>(() => notifier);

      repo = _MockContentRepository();
      container = ProviderContainer(
        overrides: [contentRepositoryProvider.overrideWithValue(repo)],
      );
      final settings = container.read(settingsViewModelProvider.notifier);
      await settings.setSelectedProvider(AiProvider.gemini);
      await settings.setSelectedModel('gemini-2.0-flash');

      vm = container.read(generateViewModelProvider.notifier);
    });

    tearDown(() {
      container.dispose();
    });

    test('notifies "Post Ready" when the app was paused', () async {
      vm.didChangeAppLifecycleState(AppLifecycleState.paused);

      await vm.generatePost('plain text news');

      expect(
        container.read(generateViewModelProvider).status,
        GenerateState.success,
      );
      expect(notifier.calls, hasLength(1));
      expect(notifier.calls.single.title, 'Post Ready');
      expect(notifier.calls.single.id, NotificationService.readyNotificationId);
    });

    test('notifies when the app is hidden', () async {
      vm.didChangeAppLifecycleState(AppLifecycleState.hidden);

      await vm.generatePost('plain text news');

      expect(notifier.calls, hasLength(1));
    });

    test('stays silent when the app is merely inactive', () async {
      // Pulling the notification shade or showing a permission dialog must not
      // produce a completion notification while the user is still in the app.
      vm.didChangeAppLifecycleState(AppLifecycleState.inactive);

      await vm.generatePost('plain text news');

      expect(
        container.read(generateViewModelProvider).status,
        GenerateState.success,
      );
      expect(notifier.calls, isEmpty);
    });

    test('stays silent while the app stays resumed', () async {
      await vm.generatePost('plain text news');

      expect(notifier.calls, isEmpty);
    });

    test(
      'notifies "Generation Failed" when a backgrounded run fails',
      () async {
        repo.queue(const ResultError(NetworkFailure('offline')));
        vm.didChangeAppLifecycleState(AppLifecycleState.paused);

        await vm.generatePost('plain text news');

        expect(
          container.read(generateViewModelProvider).status,
          GenerateState.error,
        );
        expect(notifier.calls, hasLength(1));
        expect(notifier.calls.single.title, 'Generation Failed');
        expect(
          notifier.calls.single.id,
          NotificationService.failedNotificationId,
        );
      },
    );

    test(
      'persists the finished post for a notification tap after restart',
      () async {
        await vm.generatePost('plain text news');

        expect(prefs.lastGeneratedPostJson, isNotNull);
        expect(prefs.lastGeneratedPostJson, contains('Test Headline'));
        expect(prefs.lastGeneratedPostMarkdown, 'Test Raw Markdown');
      },
    );

    test('reset clears the persisted post', () async {
      await vm.generatePost('plain text news');
      expect(prefs.lastGeneratedPostJson, isNotNull);

      vm.reset();
      // Clearing is fire-and-forget; let the microtask land.
      await Future<void>.delayed(Duration.zero);

      expect(prefs.lastGeneratedPostJson, isNull);
      expect(prefs.lastGeneratedPostMarkdown, isNull);
    });

    test('cancel clears the persisted post', () async {
      await vm.generatePost('plain text news');
      expect(prefs.lastGeneratedPostJson, isNotNull);

      vm.cancelGeneration();
      await Future<void>.delayed(Duration.zero);

      expect(prefs.lastGeneratedPostJson, isNull);
    });

    test('a failed generation keeps the previous post openable', () async {
      await vm.generatePost('plain text news');
      repo.queue(const ResultError(NetworkFailure('offline')));

      await vm.generatePost('another input');

      expect(
        container.read(generateViewModelProvider).status,
        GenerateState.error,
      );
      // The failed attempt must not wipe the post the notification points at.
      expect(prefs.lastGeneratedPostJson, contains('Test Headline'));
    });
  });
}
