import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';

/// Scripts responses per path and records every GET, standing in for the
/// pooled [ApiClient] at the `get` seam `resolveShortUrl` uses.
class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.script);

  /// path -> (statusCode, locationHeader?)
  final Map<String, (int, String?)> script;
  final List<String> calls = [];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    calls.add(path);
    final (status, location) = script[path] ?? (404, null);
    return Response<T>(
      statusCode: status,
      headers: Headers.fromMap({
        if (location != null) 'location': [location],
      }),
      requestOptions: RequestOptions(path: path),
    );
  }
}

void main() {
  group('resolveShortUrl', () {
    test(
      'non-short URLs pass through untouched with no network call',
      () async {
        final client = _FakeApiClient({});
        final scraper = WebScraperService(client);
        expect(
          await scraper.resolveShortUrl('https://www.bbc.com/sport/1'),
          'https://www.bbc.com/sport/1',
        );
        expect(client.calls, isEmpty);
      },
    );

    test('follows a t.co redirect to the final status URL', () async {
      final client = _FakeApiClient({
        'https://t.co/abc123': (302, 'https://x.com/user/status/123'),
      });
      final scraper = WebScraperService(client);
      expect(
        await scraper.resolveShortUrl('https://t.co/abc123'),
        'https://x.com/user/status/123',
      );
      expect(client.calls, ['https://t.co/abc123']);
    });

    test('chained shorteners resolve across hops', () async {
      final client = _FakeApiClient({
        'https://bit.ly/xyz': (301, 'https://t.co/chain'),
        'https://t.co/chain': (302, 'https://example.com/article'),
      });
      final scraper = WebScraperService(client);
      expect(
        await scraper.resolveShortUrl('https://bit.ly/xyz'),
        'https://example.com/article',
      );
      expect(client.calls, ['https://bit.ly/xyz', 'https://t.co/chain']);
    });

    test('relative Location is resolved against the current URL', () async {
      final client = _FakeApiClient({
        'https://bit.ly/rel': (302, '/final/story'),
      });
      final scraper = WebScraperService(client);
      expect(
        await scraper.resolveShortUrl('https://bit.ly/rel'),
        'https://bit.ly/final/story',
      );
    });

    test('a 200 (interstitial) is treated as final', () async {
      final client = _FakeApiClient({'https://t.co/page': (200, null)});
      final scraper = WebScraperService(client);
      expect(
        await scraper.resolveShortUrl('https://t.co/page'),
        'https://t.co/page',
      );
    });
  });
}
