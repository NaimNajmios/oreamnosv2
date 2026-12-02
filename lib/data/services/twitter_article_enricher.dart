import 'package:flutter/foundation.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/twitter_extractor.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/repositories/search_repository.dart';

class TwitterArticleEnrichResult {
  final String content;
  final String url;

  const TwitterArticleEnrichResult({required this.content, required this.url});
}

class TwitterArticleEnricher {
  TwitterArticleEnricher([
    ISearchRepository? searchRepo,
    WebScraperService? webScraper,
  ]) : _searchRepo = searchRepo,
       _webScraper = webScraper;

  final ISearchRepository? _searchRepo;
  final WebScraperService? _webScraper;

  ISearchRepository get _resolvedSearchRepo =>
      _searchRepo ?? getIt<ISearchRepository>();
  WebScraperService get _resolvedWebScraper =>
      _webScraper ?? getIt<WebScraperService>();

  /// Attempts to extract content from external article links found in [tweetText],
  /// or from [cardUrl] / [expandedUrls].
  ///
  /// Priority:
  /// 1. Built-in local scraper via [WebScraperService.extractArticleFromUrlInternal].
  /// 2. Fallback to Tavily Extract API via [ISearchRepository.extractFromUrl].
  ///
  /// Returns [TwitterArticleEnrichResult] if substantive content (>100 chars) is found,
  /// or `null` if no external link exists or extraction fails.
  Future<TwitterArticleEnrichResult?> enrichFromTweet(
    String tweetText, {
    String? cardUrl,
    List<String>? expandedUrls,
  }) async {
    final urls = TwitterExtractor.extractArticleUrls(
      tweetText,
      cardUrl: cardUrl,
      expandedUrls: expandedUrls,
    );
    if (urls.isEmpty) return null;

    for (final url in urls) {
      // 1. Try the ladder-backed scraper FIRST. The ladder already owns the
      //    Tavily extract stage, so a typed failure means Tavily was tried.
      var ladderCompleted = false;
      try {
        final article = await _resolvedWebScraper.extractArticleFromUrlInternal(
          url,
        );
        ladderCompleted = true;
        final cleaned = article.text.trim();
        if (cleaned.length > 100 && article.failure == null && cleaned != url) {
          return TwitterArticleEnrichResult(
            url: url,
            content: _sanitizeAndTruncate(cleaned),
          );
        }
      } catch (e) {
        debugPrint(
          'Built-in WebScraper extract failed for $url, trying Tavily fallback: $e',
        );
      }

      // 2. Tavily only when the scraper never reached the ladder. Calling it
      //    after a typed ladder failure would be a second extract for this URL.
      if (ladderCompleted) continue;
      try {
        if (await _resolvedSearchRepo.isConfigured()) {
          final tavilyContent = await _resolvedSearchRepo.extractFromUrl(url);
          final cleaned = tavilyContent.trim();
          if (cleaned.length > 100) {
            return TwitterArticleEnrichResult(
              url: url,
              content: _sanitizeAndTruncate(cleaned),
            );
          }
        }
      } catch (e) {
        debugPrint('Tavily extract fallback failed for $url: $e');
      }
    }

    return null;
  }

  static String _sanitizeAndTruncate(String text, {int maxLength = 3500}) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= maxLength) return clean;
    return '${clean.substring(0, maxLength)}...';
  }
}
