import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/extraction/extraction_models.dart';
import 'package:oreamnos/data/services/extraction/html_fetcher.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient(this.bytes, this.contentType);

  final List<int> bytes;
  final String contentType;
  Options? capturedOptions;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async {
    capturedOptions = options;
    return Response<T>(
      data: bytes as T,
      statusCode: 200,
      headers: Headers.fromMap({
        'content-type': [contentType],
      }),
      requestOptions: RequestOptions(path: path),
    );
  }
}

void main() {
  group('HtmlFetcher', () {
    test('decodes with the declared charset and disables retries', () async {
      final client = _FakeApiClient(
        latin1.encode(
          '<html><head><title>Café</title></head><body>Arsenal</body></html>',
        ),
        'text/html; charset=iso-8859-1',
      );
      final page = await HtmlFetcher(client)
          .fetch(Uri.parse('https://example.com/a'));
      expect(page.html, contains('Café'));
      expect(client.capturedOptions?.responseType, ResponseType.bytes);
      expect(client.capturedOptions?.extra?['noRetry'], isTrue);
    });

    test('uses the meta charset when Content-Type has none', () async {
      final client = _FakeApiClient(
        latin1.encode(
          '<html><head><meta charset="iso-8859-1"><title>Café</title>'
          '</head><body>Arsenal</body></html>',
        ),
        'text/html',
      );
      final page = await HtmlFetcher(client)
          .fetch(Uri.parse('https://example.com/a'));
      expect(page.html, contains('Café'));
    });

    test('rejects non-HTML responses', () async {
      final client = _FakeApiClient(
        utf8.encode('%PDF-1.4 binary'),
        'application/pdf',
      );
      expect(
        HtmlFetcher(client).fetch(Uri.parse('https://example.com/a')),
        throwsA(
          isA<ExtractionException>().having(
            (e) => e.failure,
            'failure',
            ExtractionFailure.nonHtml,
          ),
        ),
      );
    });

    test('rejects oversized bodies', () async {
      final client = _FakeApiClient(
        List<int>.filled(3 * 1024 * 1024 + 1, 60),
        'text/html',
      );
      expect(
        HtmlFetcher(client).fetch(Uri.parse('https://example.com/a')),
        throwsA(
          isA<ExtractionException>().having(
            (e) => e.failure,
            'failure',
            ExtractionFailure.tooLarge,
          ),
        ),
      );
    });
  });
}
