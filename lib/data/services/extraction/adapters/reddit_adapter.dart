import 'package:dio/dio.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';

import '../quality_scorer.dart';
import '../site_adapter.dart';

/// Reads a Reddit self-post from the public `.json` endpoint. Link posts are
/// intentionally left to the generic ladder, which follows the destination.
class RedditAdapter implements SiteAdapter {
  const RedditAdapter();

  @override
  int get priority => 50;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase().replaceFirst('www.', '');
    return (host == 'reddit.com' ||
            host == 'old.reddit.com' ||
            host == 'np.reddit.com') &&
        uri.path.contains('/comments/');
  }

  @override
  Future<ExtractedArticle?> extract(Uri uri, {CancelToken? cancelToken}) async {
    try {
      final path = uri.path.replaceFirst(RegExp(r'/$'), '');
      final endpoint = Uri.https('www.reddit.com', '$path.json', const {
        'raw_json': '1',
      });
      final response = await getIt<ApiClient>().get<List<dynamic>>(
        endpoint.toString(),
        options: Options(
          headers: const {'User-Agent': 'oreamnos/1.0 (read-only extractor)'},
          receiveTimeout: const Duration(seconds: 8),
          extra: const {'noRetry': true, 'scrape': true},
        ),
        cancelToken: cancelToken,
      );
      final listing = response.data?.first as Map?;
      final children = listing?['data']?['children'] as List?;
      final post = children?.first as Map?;
      final data = post?['data'] as Map?;
      final body = data?['selftext']?.toString().trim() ?? '';
      if (body.isEmpty) return null;

      final title = data?['title']?.toString().trim() ?? '';
      final created = data?['created_utc'];
      DateTime? publishedAt;
      if (created is num) {
        publishedAt = DateTime.fromMillisecondsSinceEpoch(
          (created * 1000).round(),
        );
      }
      final text = WebScraperService.cleanTextPreserveParagraphs(
        title.isEmpty ? body : '$title\n\n$body',
      );
      return ExtractedArticle(
        text: text,
        url: uri.toString(),
        domain: uri.host,
        pageTitle: title.isEmpty ? null : title,
        author: data?['author']?.toString(),
        publishedAt: publishedAt,
        method: 'reddit',
        quality: QualityScorer.score(text, title: title),
      );
    } catch (_) {
      return null;
    }
  }
}
