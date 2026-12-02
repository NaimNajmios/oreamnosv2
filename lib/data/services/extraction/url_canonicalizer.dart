import 'package:dio/dio.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';

/// Removes tracking noise and resolves well-known short links so the same
/// page is fetched once and has one cache key.
class UrlCanonicalizer {
  static const _stripPrefixes = ['utm_'];
  static const _stripKeys = {
    'fbclid',
    'gclid',
    'gbraid',
    'wbraid',
    'mc_cid',
    'mc_eid',
    'igshid',
    'spm',
    'ref',
    'ref_src',
    'amp',
  };
  static const _shortHosts = {
    't.co',
    'bit.ly',
    'tinyurl.com',
    'ow.ly',
    'is.gd',
    'buff.ly',
  };

  static String normalize(String text) {
    final trimmed = text.trim();
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  static String canonicalize(String input) {
    final uri = Uri.tryParse(normalize(input));
    if (uri == null) return input;
    final query = <String, String>{};
    for (final entry in uri.queryParameters.entries) {
      final key = entry.key.toLowerCase();
      if (_stripPrefixes.any(key.startsWith) || _stripKeys.contains(key)) {
        continue;
      }
      query[entry.key] = entry.value;
    }
    final defaultPort =
        (uri.scheme == 'http' && uri.port == 80) ||
        (uri.scheme == 'https' && uri.port == 443);
    // Uri.replace(fragment: '') keeps an empty fragment and renders a trailing
    // '#', which would create a second cache key for the same page.
    final canonical = uri
        .removeFragment()
        .replace(
          host: uri.host.toLowerCase(),
          port: defaultPort ? null : uri.port,
          // Passing null here keeps the ORIGINAL query; an empty map clears it.
          queryParameters: query.isEmpty ? const <String, String>{} : query,
        )
        .toString();
    // Dart renders an empty query map as a trailing '?'.
    return canonical.replaceFirst(RegExp(r'\?$'), '');
  }

  /// Only known short-link hosts are probed; a HEAD/GET follows redirects
  /// through the pooled client with retries disabled.
  static Future<String> resolveShortLink(
    String url, {
    CancelToken? cancelToken,
  }) async {
    final uri = Uri.tryParse(normalize(url));
    if (uri == null) return canonicalize(url);
    final host = uri.host.toLowerCase().replaceFirst('www.', '');
    if (!_shortHosts.contains(host)) return canonicalize(url);
    try {
      final response = await getIt<ApiClient>().get<dynamic>(
        url,
        options: Options(
          followRedirects: true,
          maxRedirects: 5,
          responseType: ResponseType.plain,
          receiveTimeout: const Duration(seconds: 5),
          extra: const {'noRetry': true, 'scrape': true},
        ),
        cancelToken: cancelToken,
      );
      return canonicalize(response.realUri.toString());
    } catch (_) {
      return canonicalize(url);
    }
  }
}
