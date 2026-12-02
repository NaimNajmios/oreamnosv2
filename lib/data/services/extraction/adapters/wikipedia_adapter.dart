import 'package:dio/dio.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';

import '../quality_scorer.dart';
import '../site_adapter.dart';

/// Reads a Wikipedia article through the MediaWiki `extracts` API, which
/// returns clean plain text without any DOM scraping.
class WikipediaAdapter implements SiteAdapter {
  const WikipediaAdapter();

  @override
  int get priority => 40;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase().replaceFirst('www.', '');
    return host.endsWith('.wikipedia.org') && uri.pathSegments.isNotEmpty;
  }

  @override
  Future<ExtractedArticle?> extract(Uri uri, {CancelToken? cancelToken}) async {
    try {
      final title = Uri.decodeComponent(uri.pathSegments.last);
      if (title.isEmpty) return null;
      final endpoint = Uri.https(uri.host, '/w/api.php', {
        'action': 'query',
        'prop': 'extracts',
        'explaintext': '1',
        'format': 'json',
        'redirects': '1',
        'titles': title,
      });
      final response = await getIt<ApiClient>().get<Map<String, dynamic>>(
        endpoint.toString(),
        options: Options(
          receiveTimeout: const Duration(seconds: 8),
          extra: const {'noRetry': true, 'scrape': true},
        ),
        cancelToken: cancelToken,
      );
      final pages = response.data?['query']?['pages'] as Map?;
      if (pages == null || pages.isEmpty) return null;
      final page = pages.values.first as Map?;
      final raw = page?['extract']?.toString().trim() ?? '';
      if (raw.isEmpty) return null;

      final text = WebScraperService.cleanTextPreserveParagraphs(raw);
      final pageTitle = page?['title']?.toString().trim() ?? title;
      return ExtractedArticle(
        text: text,
        url: uri.toString(),
        domain: uri.host,
        pageTitle: pageTitle,
        method: 'wikipedia',
        quality: QualityScorer.score(text, title: pageTitle),
      );
    } catch (_) {
      return null;
    }
  }
}
