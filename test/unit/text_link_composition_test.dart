import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/repositories/content_repository.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/models/extraction_failure.dart';
import 'package:oreamnos/ui/features/generate/view_models/generate_state.dart';
import 'package:oreamnos/ui/features/generate/view_models/generate_view_model.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWebScraperService extends WebScraperService {
  final Map<String, ExtractedArticle> articlesByUrl = {};

  @override
  Future<ExtractedArticle> extractArticleFromUrlInternal(String url) async {
    return articlesByUrl[url] ??
        ExtractedArticle(
          text: url,
          url: url,
          domain: '',
          failure: ExtractionFailure.empty,
        );
  }

  @override
  Future<String> resolveShortUrl(String url, {CancelToken? cancelToken}) async {
    return url;
  }
}

class _FakeRepository implements IContentRepository {
  dynamic lastContent;

  String get lastContentText => lastContent is ExtractedArticle
      ? (lastContent as ExtractedArticle).text
      : '$lastContent';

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
    lastContent = content;
    return const ResultSuccess(
      CuratedPost(
        title: 'Generated Title',
        bodyMarkdown: 'Generated body.',
        hashtags: [],
        source: SourceAttribution(label: 'source'),
        rawMarkdown: 'Generated Title\n\nGenerated body.',
      ),
    );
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
    return ResultSuccess(original);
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
    return const ResultSuccess('Generated');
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

ExtractedArticle _article(String url, String text) => ExtractedArticle(
  text: text,
  url: url,
  domain: Uri.parse(url).host,
  pageTitle: 'Report',
  siteName: 'Example',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GenerateViewModel text+link composition', () {
    late _FakeRepository repo;
    late _FakeWebScraperService scraper;
    late ProviderContainer container;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const storage = FlutterSecureStorage();
      final prefService = PreferencesService(
        prefs: prefs,
        secureStorage: storage,
      );
      await getIt.reset();
      await configureDependencies();
      getIt.allowReassignment = true;
      getIt.registerLazySingleton<PreferencesService>(() => prefService);
      getIt.registerLazySingleton<UsageService>(() => UsageService(prefs));
      getIt.registerLazySingleton<LogService>(() => LogService(prefs));

      repo = _FakeRepository();
      scraper = _FakeWebScraperService();
      getIt.registerLazySingleton<WebScraperService>(() => scraper);

      container = ProviderContainer(
        overrides: [contentRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final settings = container.read(settingsViewModelProvider.notifier);
      await settings.setSelectedProvider(AiProvider.gemini);
      await settings.setSelectedModel('gemini-1.5-flash');
      await settings.setApiKey(AiProvider.gemini, 'fake-key');
    });

    GenerateViewModel notifier() =>
        container.read(generateViewModelProvider.notifier);

    test(
      'article link content is appended after the verbatim user text',
      () async {
        const input = 'My take on the Arsenal win https://example.com/report';
        scraper.articlesByUrl['https://example.com/report'] = _article(
          'https://example.com/report',
          'Saka scored twice as Arsenal beat Chelsea 2-0 at the Emirates.',
        );

        await notifier().generatePost(input);

        final state = container.read(generateViewModelProvider);
        expect(state.status, GenerateState.success);
        expect(state.linkedContentStatus, LinkedContentStatus.appended);
        expect(state.linkedUrl, 'https://example.com/report');

        final content = repo.lastContentText;
        // Original text first, verbatim (raw URL included)…
        expect(content, startsWith(input));
        // …then the extracted linked content appended.
        expect(
          content,
          contains('LINKED CONTENT (https://example.com/report):'),
        );
        expect(
          content,
          contains('Saka scored twice as Arsenal beat Chelsea 2-0'),
        );
        expect(
          content.indexOf('LINKED CONTENT'),
          greaterThan(content.indexOf('My take on the Arsenal win')),
        );
      },
    );

    test(
      'failed extraction falls back to the original text and reports failed',
      () async {
        const input =
            'My take with an unreadable link https://example.com/blocked';
        // No canned article for this URL → fake scraper returns a failure.

        await notifier().generatePost(input);

        final state = container.read(generateViewModelProvider);
        expect(state.status, GenerateState.success);
        expect(state.linkedContentStatus, LinkedContentStatus.failed);
        expect(repo.lastContentText, contains(input));
        expect(repo.lastContentText, isNot(contains('LINKED CONTENT')));
      },
    );

    test('every detected link (up to 3) is fetched and appended in order', () async {
      const input =
          'Two reads https://one.example.com/a and https://two.example.com/b today';
      scraper.articlesByUrl['https://one.example.com/a'] = _article(
        'https://one.example.com/a',
        'First linked body.',
      );
      scraper.articlesByUrl['https://two.example.com/b'] = _article(
        'https://two.example.com/b',
        'Second linked body.',
      );

      await notifier().generatePost(input);

      final state = container.read(generateViewModelProvider);
      expect(state.linkedContentStatus, LinkedContentStatus.appended);
      final content = repo.lastContentText;
      expect(content, startsWith(input));
      expect(content, contains('LINKED CONTENT (https://one.example.com/a):'));
      expect(content, contains('First linked body.'));
      expect(content, contains('LINKED CONTENT (https://two.example.com/b):'));
      expect(content, contains('Second linked body.'));
      expect(
        content.indexOf('First linked body'),
        lessThan(content.indexOf('Second linked body')),
      );
    });

    test(
      'long user text is preserved whole; the appended tail is budgeted',
      () async {
        final userText =
            'USERSTART ${'word ' * 1400}USEREND https://example.com/big';
        final bigArticle = List.generate(
          2000,
          (i) => 'Sentence number $i with verified facts.',
        ).join(' ');
        scraper.articlesByUrl['https://example.com/big'] = _article(
          'https://example.com/big',
          bigArticle,
        );

        await notifier().generatePost(userText);

        final content = repo.lastContentText;
        // User text survives intact at the head of the prompt…
        expect(content, startsWith('USERSTART '));
        expect(content, contains('USEREND'));
        // …the appended article is present but cut to the shared budget,
        // so its final sentences never arrive.
        expect(content, contains('Sentence number 0'));
        expect(content, isNot(contains('Sentence number 1999')));
        expect(content.length, lessThanOrEqualTo(24000 + 400));
      },
    );

    test('text without a link never reports linked status', () async {
      await notifier().generatePost('Just a match report with no links');

      final state = container.read(generateViewModelProvider);
      expect(state.status, GenerateState.success);
      expect(state.linkedContentStatus, LinkedContentStatus.none);
      expect(state.linkedUrl, isEmpty);
      expect(repo.lastContentText, contains('Just a match report'));
    });
  });
}
