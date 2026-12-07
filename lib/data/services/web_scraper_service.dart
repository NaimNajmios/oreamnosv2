import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/domain/services/input_parser.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/extraction/fallback_ladder.dart';
import 'package:oreamnos/domain/models/curated_post.dart';

/// Public facade for web extraction.
///
/// All strategy logic now lives in [ExtractionLadder]; this class keeps the
/// historical API (URL helpers, static wrappers, text cleaner) so existing
/// callers and fakes do not need to change.
@lazySingleton
class WebScraperService {
  WebScraperService([ApiClient? client]) : _client = client;

  final ApiClient? _client;

  /// Kept so subclasses/fakes that inject a client keep working.
  ApiClient? get injectedClient => _client;

  /// Checks if the input is a valid URL (Android `WebContentExtractor.isUrl`
  /// parity: allocation-free prefix scan + scheme/ www./bare-domain forms).
  static bool isUrl(String text) {
    final t = text.trim();
    if (t.length <= 5) return false;
    if (t.contains(' ')) return false;
    final lower = t.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return true;
    }
    if (lower.startsWith('www.') && t.contains('.')) return true;
    // Bare domain: contains a dot, no spaces, suffix looks like a TLD.
    if (!t.contains('.')) return false;
    if (t.contains('@') && !t.contains('/')) return false;
    final uri = Uri.tryParse(t);
    if (uri == null) return false;
    if (uri.isScheme('http') || uri.isScheme('https')) return true;
    // No scheme — accept host-like strings (caller normalizes with https://).
    final host = t.split('/').first;
    if (!host.contains('.')) return false;
    final tld = host.split('.').last.toLowerCase();
    if (tld.length < 2 || tld.length > 6) return false;
    if (RegExp(r'[^a-z]').hasMatch(tld)) return false;
    return true;
  }

  /// Normalizes user input into a fetchable URL (adds https:// when missing).
  static String normalizeUrl(String text) {
    final t = text.trim();
    final lower = t.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) return t;
    return 'https://$t';
  }

  /// True when [url]'s host is a known shortener (`t.co`, `bit.ly`, …)
  /// whose only job is redirecting to the real destination.
  static bool isShortUrl(String url) => InputParser.isShortLink(url);

  /// Follows redirects for a short link and returns the final URL.
  ///
  /// Manual GET redirect loop (`followRedirects: false`, chase `Location`
  /// ourselves, max 3 hops): shorteners answer a GET with an immediate
  /// 3xx + near-empty body, while HEAD is often blocked outright (X/`t.co`
  /// returns 403/405 to HEAD) — the previous HEAD-based resolver silently
  /// gave up on exactly those links. Any failure or non-short input
  /// returns [url] unchanged so callers can treat resolution as
  /// best-effort and never fail a generation on it.
  Future<String> resolveShortUrl(String url, {CancelToken? cancelToken}) async {
    var current = InputParser.normalize(url);
    if (!isShortUrl(current)) return url;

    final client = _client ?? getIt<ApiClient>();
    for (var hop = 0; hop < 3; hop++) {
      String? next;
      try {
        final response = await client.get<dynamic>(
          current,
          options: Options(
            followRedirects: false,
            validateStatus: (_) => true,
            responseType: ResponseType.plain,
            headers: const {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                  '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
              'Accept': 'text/html,application/xhtml+xml,*/*;q=0.8',
            },
            receiveTimeout: const Duration(seconds: 5),
            extra: const {'noRetry': true, 'scrape': true},
          ),
          cancelToken: cancelToken,
        );
        final status = response.statusCode ?? 0;
        if (status >= 300 && status < 400) {
          final location = response.headers.value('location');
          if (location == null || location.isEmpty) return current;
          next = Uri.parse(current).resolve(location).toString();
        } else {
          // 2xx (or an error status): the shortener served a page instead
          // of redirecting (interstitial) — treat this URL as final.
          return response.realUri.toString();
        }
      } on DioException catch (e) {
        // validateStatus accepts everything, so failures here are network
        // errors / cancellation — except a redirect surfaced as an error
        // by an interceptor, which still carries its Location header.
        final response = e.response;
        final status = response?.statusCode ?? 0;
        final location = response?.headers.value('location');
        if (status >= 300 &&
            status < 400 &&
            location != null &&
            location.isNotEmpty) {
          next = Uri.parse(current).resolve(location).toString();
        } else {
          return current;
        }
      } catch (_) {
        return current;
      }
      if (next == current) return current;
      current = next;
      if (!isShortUrl(current)) return current;
    }
    return current;
  }

  /// Legacy string-only extraction (kept for compat). Delegates to structured version.
  static Future<String> extractTextFromUrl(String url) async {
    final article = await extractArticleFromUrl(url);
    return article.text;
  }

  /// Static wrapper for backward compat (calls injected instance).
  static Future<ExtractedArticle> extractArticleFromUrl(String url) {
    return getIt<WebScraperService>().extractArticleFromUrlInternal(url);
  }

  /// Instance extraction via the pooled [ApiClient] and the shared ladder.
  Future<ExtractedArticle> extractArticleFromUrlInternal(String url) async {
    final ladder = getIt.isRegistered<ExtractionLadder>()
        ? getIt<ExtractionLadder>()
        : ExtractionLadder();
    return ladder.extract(url);
  }

  static String _cleanText(String text) {
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Promotional/boilerplate line patterns (Android parity).
  static final List<RegExp> _promoPatterns = [
    RegExp(r'click here.*', caseSensitive: false),
    RegExp(r'share this.*', caseSensitive: false),
    RegExp(r'subscribe.*', caseSensitive: false),
    RegExp(r'sign up for.*newsletter.*', caseSensitive: false),
  ];

  /// Preserve paragraph breaks (double newline) while collapsing intra-paragraph whitespace.
  static String cleanTextPreserveParagraphs(String text) {
    // Normalize line breaks, split into paragraphs, clean each, rejoin with \n\n
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    // Collapse 3+ newline runs (Android multipleNewlines parity).
    final collapsed = normalized.replaceAll(RegExp(r'\n\s*\n\s*\n+'), '\n\n');
    final paragraphs = collapsed.split(RegExp(r'\n\s*\n'));
    final cleaned = paragraphs
        .map((p) {
          var line = p
              .replaceAll(RegExp(r'[ \t]+'), ' ')
              .replaceAll(RegExp(r'\n\s*'), ' ')
              .trim();
          for (final pattern in _promoPatterns) {
            line = line.replaceAll(pattern, '').trim();
          }
          return line;
        })
        .where((p) => p.isNotEmpty)
        .toList();
    if (cleaned.isEmpty) return _cleanText(text);
    return cleaned.join('\n\n').trim();
  }
}
