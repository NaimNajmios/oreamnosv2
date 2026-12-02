import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/services/extraction/url_canonicalizer.dart';

void main() {
  group('UrlCanonicalizer', () {
    test('adds https when the scheme is missing', () {
      expect(
        UrlCanonicalizer.normalize('www.example.com/news'),
        'https://www.example.com/news',
      );
    });

    test('strips tracking parameters, fragment and default port', () {
      final result = UrlCanonicalizer.canonicalize(
        'https://WWW.Example.com:443/a/b?utm_source=x&id=7&fbclid=abc#top',
      );
      expect(result, 'https://www.example.com/a/b?id=7');
    });

    test('keeps meaningful query parameters', () {
      final result = UrlCanonicalizer.canonicalize(
        'https://example.com/story?id=42&page=2',
      );
      expect(result, contains('id=42'));
      expect(result, contains('page=2'));
    });

    test('non-short hosts are canonicalised without a network call', () async {
      final result = await UrlCanonicalizer.resolveShortLink(
        'https://example.com/a?utm_source=x',
      );
      expect(result, 'https://example.com/a');
    });
  });
}
