import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/extraction_cache.dart';
import 'package:oreamnos/data/services/extraction/extraction_models.dart';
import 'package:oreamnos/data/services/extraction/fallback_ladder.dart';
import 'package:oreamnos/data/services/extraction/html_fetcher.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/models/tavily_search.dart';
import 'package:oreamnos/domain/repositories/search_repository.dart';
import 'package:oreamnos/data/services/extraction/site_adapter.dart';

class _FakeSearchRepository implements ISearchRepository {
  int extractCalls = 0;

  @override
  Future<bool> isConfigured() async => true;

  @override
  Future<String> extractFromUrl(String url) async {
    extractCalls++;
    return 'Tavily recovered this article. ${'Detailed report. ' * 30}';
  }

  @override
  Future<TavilySearchResponse> searchContext({
    required String query,
    int maxResults = 3,
    bool includeAnswer = true,
  }) async => throw UnimplementedError();

  @override
  Future<Result<TavilySearchResponse>> search(
    SearchOptions options, {
    CancelToken? cancelToken,
  }) async => ResultSuccess(
    await searchContext(
      query: options.query,
      maxResults: options.maxResults,
      includeAnswer: options.includeAnswer,
    ),
  );

  @override
  Future<Result<String>> extract(
    String url, {
    CancelToken? cancelToken,
    String? query,
  }) async => ResultSuccess(await extractFromUrl(url));

  @override
  Future<SearchConnectionResult> testConnection({String? apiKey}) async =>
      const SearchConnectionResult.success();
}

class _BlockedFetcher extends HtmlFetcher {
  _BlockedFetcher() : super(ApiClient());

  int calls = 0;

  @override
  Future<FetchedPage> fetch(
    Uri uri, {
    bool mobile = false,
    CancelToken? cancelToken,
  }) async {
    calls++;
    throw const ExtractionException(
      ExtractionFailure.blocked,
      'blocked by bot protection',
    );
  }
}

/// Fetcher whose every response "redirected" to an X status URL.
class _RedirectingFetcher extends HtmlFetcher {
  _RedirectingFetcher() : super(ApiClient());

  @override
  Future<FetchedPage> fetch(
    Uri uri, {
    bool mobile = false,
    CancelToken? cancelToken,
  }) async {
    return FetchedPage(
      html: '<html><body>app shell junk</body></html>',
      contentType: 'text/html',
      finalUri: Uri.parse('https://x.com/user/status/123'),
    );
  }
}

class _FakeXAdapter implements SiteAdapter {
  @override
  int get priority => 10;

  @override
  bool canHandle(Uri uri) => uri.host == 'x.com';

  @override
  Future<ExtractedArticle?> extract(Uri uri, {CancelToken? cancelToken}) async {
    return ExtractedArticle(
      text: 'Tweet body recovered by the adapter.',
      url: uri.toString(),
      domain: uri.host,
      method: 'fake-adapter',
      quality: 1.0,
    );
  }
}

void main() {
  late _FakeSearchRepository repo;

  setUp(() {
    repo = _FakeSearchRepository();
    if (!getIt.isRegistered<ISearchRepository>()) {
      getIt.registerLazySingleton<ISearchRepository>(() => repo);
    }
  });

  tearDown(() {
    if (getIt.isRegistered<ISearchRepository>()) {
      getIt.unregister<ISearchRepository>();
    }
  });

  ExtractionLadder ladderFor(_BlockedFetcher fetcher) => ExtractionLadder(
    fetcher: fetcher,
    cache: ExtractionCache(),
    adapters: const [],
  );

  test('calls Tavily at most once across the whole ladder', () async {
    final fetcher = _BlockedFetcher();
    final result = await ladderFor(fetcher)
        .extract('https://example.com/article?utm_source=x');

    expect(repo.extractCalls, 1);
    expect(result.method, 'tavily');
    expect(result.failure, isNull);
    expect(result.text, contains('Tavily recovered'));
    expect(fetcher.calls, 3); // desktop, AMP, mobile
  });

  test(
    'typed failure is returned when remote fallbacks are disabled',
    () async {
      final fetcher = _BlockedFetcher();
      final result = await ladderFor(fetcher).extract(
        'https://example.com/article',
        options: const ExtractionLadderOptions(allowTavily: false),
      );

      expect(repo.extractCalls, 0);
      expect(result.method, 'none');
      expect(result.failure, ExtractionFailure.blocked);
      // Legacy boundary contract is preserved for existing callers.
      expect(result.text, 'https://example.com/article');
    },
  );

  test('canonical URL cache prevents a second fetch', () async {
    final fetcher = _BlockedFetcher();
    final ladder = ladderFor(fetcher);
    final url = 'https://example.com/article?utm_source=x';

    await ladder.extract(url);
    final callsAfterFirst = fetcher.calls;
    await ladder.extract('https://example.com/article');

    expect(fetcher.calls, callsAfterFirst);
    expect(repo.extractCalls, 1);
  });

  test(
    'a failed URL is negative-cached instead of replaying the ladder',
    () async {
      final fetcher = _BlockedFetcher();
      final ladder = ladderFor(fetcher);
      const options = ExtractionLadderOptions(allowTavily: false);

      await ladder.extract('https://example.com/paywalled', options: options);
      final callsAfterFirst = fetcher.calls;
      await ladder.extract('https://example.com/paywalled', options: options);

      expect(callsAfterFirst, greaterThan(0));
      expect(fetcher.calls, callsAfterFirst);
    },
  );

  test(
    'a fetch redirect to an adapter host is re-routed to that adapter',
    () async {
      final ladder = ExtractionLadder(
        fetcher: _RedirectingFetcher(),
        cache: ExtractionCache(),
        adapters: [_FakeXAdapter()],
      );

      final result = await ladder.extract('https://t.co/abc123');

      expect(result.method, 'fake-adapter');
      expect(result.failure, isNull);
      expect(result.text, contains('Tweet body recovered'));
      expect(result.url, 'https://x.com/user/status/123');
    },
  );
}
