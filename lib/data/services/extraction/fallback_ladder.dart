import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/extraction_cache.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/repositories/search_repository.dart';

import 'adapters/reddit_adapter.dart';
import 'adapters/twitter_adapter.dart';
import 'adapters/wikipedia_adapter.dart';
import 'direct_extractor.dart';
import 'extraction_models.dart';
import 'html_fetcher.dart';
import 'quality_scorer.dart';
import 'site_adapter.dart';
import 'url_canonicalizer.dart';

/// The single owner of the extraction fallback ladder. Tavily is called at
/// most once per URL, and site-specific adapters run before generic fetching.
class ExtractionLadder {
  // Nullable constructor parameters stay injectable for tests; the getters
  // below resolve defaults lazily from getIt.
  // ignore: prefer_initializing_formals
  ExtractionLadder({
    HtmlFetcher? fetcher,
    ExtractionCache? cache,
    List<SiteAdapter>? adapters,
  }) : _fetcher = fetcher, // ignore: prefer_initializing_formals
       _cache = cache, // ignore: prefer_initializing_formals
       _adapters = adapters; // ignore: prefer_initializing_formals

  final HtmlFetcher? _fetcher;
  final ExtractionCache? _cache;
  final List<SiteAdapter>? _adapters;

  HtmlFetcher get fetcher => _fetcher ?? getIt<HtmlFetcher>();
  ExtractionCache get cache => _cache ?? getIt<ExtractionCache>();
  List<SiteAdapter> get adapters =>
      _adapters ??
      const <SiteAdapter>[
        TwitterAdapter(),
        RedditAdapter(),
        WikipediaAdapter(),
      ];

  /// A failed URL used to pay the whole 30 s ladder on every generation, and
  /// two concurrent generations of the same URL ran it twice.
  final Map<String, DateTime> _recentFailures = {};
  final Map<String, Future<ExtractedArticle>> _inFlight = {};
  static const Duration _negativeTtl = Duration(minutes: 5);

  /// Public entry point. The whole ladder is bounded so a slow remote hop
  /// cannot hold the generation pipeline open indefinitely.
  Future<ExtractedArticle> extract(
    String input, {
    ExtractionLadderOptions options = const ExtractionLadderOptions(),
    CancelToken? cancelToken,
  }) async {
    final requestedUrl = UrlCanonicalizer.normalize(input);
    final domain = Uri.tryParse(requestedUrl)?.host ?? '';
    final canonical = UrlCanonicalizer.canonicalize(requestedUrl);

    final failedAt = _recentFailures[canonical];
    if (failedAt != null &&
        DateTime.now().difference(failedAt) < _negativeTtl &&
        cancelToken?.isCancelled != true) {
      return _failed(requestedUrl, domain, ExtractionFailure.empty);
    }
    final existing = _inFlight[canonical];
    if (existing != null) return existing;

    final future = _extract(input, options: options, cancelToken: cancelToken)
        .timeout(
          AppConstants.extractionLadderBudget,
          onTimeout: () =>
              _failed(requestedUrl, domain, ExtractionFailure.timeout),
        );
    _inFlight[canonical] = future;
    try {
      final result = await future;
      if (cancelToken?.isCancelled != true &&
          (result.failure != null || result.text.trim().isEmpty)) {
        if (_recentFailures.length > 64) {
          _recentFailures.remove(_recentFailures.keys.first);
        }
        _recentFailures[canonical] = DateTime.now();
      }
      return result;
    } catch (_) {
      return _failed(requestedUrl, domain, ExtractionFailure.empty);
    } finally {
      _inFlight.remove(canonical);
    }
  }

  Future<ExtractedArticle> _extract(
    String input, {
    ExtractionLadderOptions options = const ExtractionLadderOptions(),
    CancelToken? cancelToken,
  }) async {
    final useWayback =
        options.allowWayback ||
        (getIt.isRegistered<PreferencesService>() &&
            getIt<PreferencesService>().useWaybackFallback);
    final effectiveOptions = ExtractionLadderOptions(
      allowTavily: options.allowTavily,
      allowWayback: useWayback,
      allowMobileAmp: options.allowMobileAmp,
    );

    var requestedUrl = UrlCanonicalizer.normalize(input);
    final parsedUri = Uri.tryParse(requestedUrl);
    if (parsedUri == null) {
      return _failed(requestedUrl, '', ExtractionFailure.unsupported);
    }
    var uri = parsedUri;
    var domain = uri.host;
    final canonical = UrlCanonicalizer.canonicalize(requestedUrl);

    // Short links (t.co/bit.ly/…) must resolve before any site adapter or
    // generic fetch sees them — a t.co tweet otherwise never reaches the
    // Twitter adapter. Best-effort: failures keep the original URL and the
    // ladder's own fetch follows whatever redirect it can.
    if (WebScraperService.isShortUrl(requestedUrl) &&
        getIt.isRegistered<WebScraperService>()) {
      try {
        final resolved = await getIt<WebScraperService>().resolveShortUrl(
          requestedUrl,
          cancelToken: cancelToken,
        );
        final resolvedUri = Uri.tryParse(resolved);
        if (resolvedUri != null &&
            resolvedUri.toString() != requestedUrl &&
            resolvedUri.host.isNotEmpty) {
          requestedUrl = resolvedUri.toString();
          uri = resolvedUri;
          domain = resolvedUri.host;
        }
      } catch (_) {
        // Resolution is an optimisation; the ladder still tries the
        // original URL below.
      }
    }

    final cached = cache.get(canonical);
    if (cached != null) return cached;

    ExtractionFailure? lastFailure;

    // 1. Site adapters (X/Twitter today, others added behind the same seam).
    final orderedAdapters = [...adapters]
      ..sort((a, b) => b.priority.compareTo(a.priority));
    for (final adapter in orderedAdapters) {
      if (!adapter.canHandle(uri)) continue;
      try {
        final article = await adapter.extract(uri, cancelToken: cancelToken);
        if (_usable(article)) {
          cache.put(canonical, article!);
          return article;
        }
      } catch (e) {
        debugPrint('Site adapter ${adapter.runtimeType} failed: $e');
        lastFailure ??= ExtractionFailure.unsupported;
      }
    }

    Future<ExtractionOutcome?> attempt(
      Uri target, {
      bool mobile = false,
    }) async {
      try {
        final page = await fetcher.fetch(
          target,
          mobile: mobile,
          cancelToken: cancelToken,
        );
        // The fetch may have been redirected (e.g. an unresolved t.co
        // landing on x.com). If the final host is adapter-handled, route
        // to that adapter now — adapters only saw the original URI before.
        if (page.finalUri.toString() != target.toString()) {
          for (final adapter in orderedAdapters) {
            if (!adapter.canHandle(page.finalUri)) continue;
            try {
              final article = await adapter.extract(
                page.finalUri,
                cancelToken: cancelToken,
              );
              if (_usable(article)) {
                return ExtractionOutcome(
                  article: article!,
                  method: article.method ?? 'adapter',
                  quality: article.quality ?? 1.0,
                );
              }
            } catch (e) {
              debugPrint('Redirect adapter ${adapter.runtimeType} failed: $e');
            }
          }
        }
        // Parsing HTML and running readability are CPU-bound; keep them off
        // the UI isolate. FetchedPage / ExtractionOutcome are pure Dart.
        // Metadata (domain/title/canonical) describes the final page, so
        // pass the post-redirect URL, not the originally requested one.
        return await Isolate.run(
          () => const DirectExtractor().extract(
            page,
            requestedUrl: page.finalUri.toString(),
          ),
        );
      } on ExtractionException catch (e) {
        lastFailure = e.failure;
        HtmlFetcher.describeFailure(e, target.toString());
        return null;
      } catch (e) {
        debugPrint('Web extraction failed for $target: $e');
        lastFailure ??= ExtractionFailure.empty;
        return null;
      }
    }

    // 2. Direct desktop fetch: JSON-LD → Readability → DOM, gated on quality.
    final direct = await attempt(uri);
    if (_usable(direct?.article)) {
      cache.put(canonical, direct!.article);
      return direct.article;
    }
    lastFailure ??= ExtractionFailure.empty;

    // 3. Mobile UA / AMP variant for JS-heavy or desktop-gated pages.
    if (effectiveOptions.allowMobileAmp) {
      final amp = _ampCandidate(uri);
      if (amp != null) {
        final ampResult = await attempt(amp, mobile: true);
        if (_usable(ampResult?.article)) {
          cache.put(canonical, ampResult!.article);
          return ampResult.article;
        }
      }
      final mobileResult = await attempt(uri, mobile: true);
      if (_usable(mobileResult?.article)) {
        cache.put(canonical, mobileResult!.article);
        return mobileResult.article;
      }
    }

    // 4. Tavily Extract — remote fallback, at most ONE call per URL.
    if (effectiveOptions.allowTavily) {
      try {
        if (getIt.isRegistered<ISearchRepository>()) {
          final repo = getIt<ISearchRepository>();
          if (await repo.isConfigured()) {
            final result = await repo.extract(
              canonical,
              cancelToken: cancelToken,
            );
            final raw = result.fold((data) => data, (_) => '');
            final text = WebScraperService.cleanTextPreserveParagraphs(raw);
            if (text.length > AppConstants.minExtractionChars &&
                !QualityScorer.isInterstitial(text)) {
              final article = ExtractedArticle(
                text: text,
                url: requestedUrl,
                domain: domain,
                method: 'tavily',
                quality: QualityScorer.score(text),
                canonicalUrl: canonical,
              );
              cache.put(canonical, article);
              return article;
            }
            lastFailure = ExtractionFailure.empty;
          }
        }
      } catch (e) {
        debugPrint('Tavily extract fallback failed in ladder: $e');
        lastFailure ??= ExtractionFailure.empty;
      }
    }

    // 5. Wayback snapshot — opt-in in Settings; also sends the URL off-device.
    if (effectiveOptions.allowWayback) {
      final snapshot = await _fetchWayback(canonical, cancelToken);
      if (snapshot != null) {
        final result = await attempt(snapshot, mobile: false);
        if (_usable(result?.article)) {
          final article = result!.article.copyWith(
            method: 'wayback',
            quality: result.quality,
          );
          cache.put(canonical, article);
          return article;
        }
      }
    }

    return _failed(
      requestedUrl,
      domain,
      lastFailure ?? ExtractionFailure.empty,
      canonical: canonical,
    );
  }

  Future<Uri?> _fetchWayback(String canonical, CancelToken? cancelToken) async {
    try {
      final api = Uri.https('archive.org', '/wayback/available', {
        'url': canonical,
      });
      final response = await getIt<ApiClient>().get<Map<String, dynamic>>(
        api.toString(),
        options: Options(
          receiveTimeout: const Duration(seconds: 5),
          extra: const {'noRetry': true, 'scrape': true},
        ),
        cancelToken: cancelToken,
      );
      final snapshots =
          response.data?['archived_snapshots'] as Map<String, dynamic>?;
      final closest = snapshots?['closest'] as Map<String, dynamic>?;
      final timestamp = closest?['timestamp']?.toString();
      final original = closest?['url']?.toString();
      if (timestamp == null || original == null) return null;
      return Uri.parse('https://web.archive.org/web/${timestamp}id_/$original');
    } catch (e) {
      debugPrint('Wayback lookup failed: $e');
      return null;
    }
  }

  static bool _usable(ExtractedArticle? article) =>
      article != null &&
      article.failure == null &&
      article.text.trim().isNotEmpty &&
      (article.quality ?? 1.0) >= AppConstants.minExtractionQuality;

  static Uri? _ampCandidate(Uri uri) {
    if (uri.path.endsWith('/amp')) return null;
    final path = uri.path.isEmpty ? '/amp' : '${uri.path}/amp';
    return uri.replace(
      path: path,
      queryParameters: {...uri.queryParameters, 'amp': '1'},
    );
  }

  static ExtractedArticle _failed(
    String url,
    String domain,
    ExtractionFailure failure, {
    String? canonical,
  }) {
    return ExtractedArticle(
      // Keep the legacy boundary contract: callers compare `text == url`.
      text: url,
      url: url,
      domain: domain,
      method: 'none',
      quality: 0,
      failure: failure,
      canonicalUrl: canonical,
    );
  }
}
