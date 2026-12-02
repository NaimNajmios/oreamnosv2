import 'package:dio/dio.dart';
import 'package:html/parser.dart' show parse;
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/twitter_article_enricher.dart';
import 'package:oreamnos/data/services/twitter_extractor.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';

import '../site_adapter.dart';

/// X/Twitter status links. Moved verbatim out of `WebScraperService` so the
/// ladder has a single, ordered place for site-specific handling.
class TwitterAdapter implements SiteAdapter {
  const TwitterAdapter();

  @override
  int get priority => 100;

  @override
  bool canHandle(Uri uri) => TwitterExtractor.isTwitterUrl(uri.toString());

  @override
  Future<ExtractedArticle?> extract(Uri uri, {CancelToken? cancelToken}) async {
    final url = uri.toString();
    var tweet = await TwitterExtractor.extractViaFxTwitter(url);
    if (tweet == null || !tweet.isValid) {
      tweet = await TwitterExtractor.extractViaVxTwitter(url);
    }
    if (tweet == null || !tweet.isValid) {
      // Independent fallback: X's own documented oEmbed endpoint. Unlike
      // Fx/Vx Twitter it is a different codebase, though it returns embed
      // HTML rather than structured data.
      tweet = await _extractViaOEmbed(url);
    }
    if (tweet == null || !tweet.isValid) return null;

    final enricher = getIt.isRegistered<TwitterArticleEnricher>()
        ? getIt<TwitterArticleEnricher>()
        : TwitterArticleEnricher(
            null,
            getIt.isRegistered<WebScraperService>()
                ? getIt<WebScraperService>()
                : null,
          );
    final enrichment = await enricher.enrichFromTweet(
      tweet.text,
      cardUrl: tweet.cardUrl,
      expandedUrls: tweet.expandedUrls,
    );

    return ExtractedArticle(
      text: TwitterExtractor.formatForAiPrompt(
        tweet,
        linkedArticleContent: enrichment?.content,
        linkedArticleUrl: enrichment?.url,
      ),
      url: url,
      domain: 'x.com',
      pageTitle: 'X/Twitter Post',
      method: 'twitter',
      quality: 1.0,
    );
  }

  static Future<TweetContent?> _extractViaOEmbed(String url) async {
    try {
      final endpoint = Uri.https('publish.x.com', '/oembed', {
        'url': url,
        'omit_script': '1',
      });
      final response = await getIt<ApiClient>().get<Map<String, dynamic>>(
        endpoint.toString(),
        options: Options(
          receiveTimeout: const Duration(seconds: 8),
          extra: const {'noRetry': true, 'scrape': true},
        ),
      );
      final html = response.data?['html']?.toString();
      if (html == null || html.isEmpty) return null;
      final document = parse(html);
      final paragraph =
          document.querySelector('blockquote p') ?? document.querySelector('p');
      final text = paragraph?.text.trim() ?? '';
      if (text.isEmpty) return null;
      return TweetContent(
        text: text,
        authorName: response.data?['author_name']?.toString() ?? '',
        authorHandle: '',
        sourceUrl: url,
      );
    } catch (_) {
      return null;
    }
  }
}
