import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/services/extraction/json_ld_extractor.dart';

String _page(Object? data) =>
    '<html><head><script type="application/ld+json">'
    '${jsonEncode(data)}'
    '</script></head><body><p>stub</p></body></html>';

void main() {
  group('JsonLdExtractor', () {
    test('reads articleBody through @graph', () {
      final body = 'Arsenal dominated the match. ${'full report ' * 60}';
      final metadata = JsonLdExtractor.extract(
        _page({
          '@context': 'https://schema.org',
          '@graph': [
            {'@type': 'WebSite', 'name': 'Example'},
            {
              '@type': 'NewsArticle',
              'headline': 'Arsenal dominate Chelsea',
              'articleBody': body,
              'datePublished': '2026-11-27T10:00:00Z',
              'author': {'@type': 'Person', 'name': 'Jane Doe'},
              'image': ['https://example.com/a.jpg'],
            },
          ],
        }),
      );
      expect(metadata, isNotNull);
      expect(metadata!.hasUsableBody, isTrue);
      expect(metadata.body, contains('Arsenal dominated'));
      expect(metadata.title, 'Arsenal dominate Chelsea');
      expect(metadata.author, 'Jane Doe');
      expect(metadata.imageUrl, 'https://example.com/a.jpg');
      expect(metadata.publishedAt?.toUtc().hour, 10);
    });

    test('handles an array of nodes with author and image objects', () {
      final metadata = JsonLdExtractor.extract(
        _page([
          {'@type': 'BreadcrumbList', 'name': 'crumbs'},
          {
            '@type': 'Article',
            'headline': 'Transfer update',
            'articleBody': 'A long enough body. ${'transfer ' * 80}',
            'author': [
              {'name': 'John Smith'},
            ],
            'image': {
              '@type': 'ImageObject',
              'url': 'https://example.com/b.jpg',
            },
          },
        ]),
      );
      expect(metadata?.author, 'John Smith');
      expect(metadata?.imageUrl, 'https://example.com/b.jpg');
    });

    test('returns metadata without a body instead of discarding it', () {
      final metadata = JsonLdExtractor.extract(
        _page({
          '@type': 'NewsArticle',
          'headline': 'Headline only',
          'datePublished': '2026-11-27T10:00:00Z',
        }),
      );
      expect(metadata, isNotNull);
      expect(metadata!.hasUsableBody, isFalse);
      expect(metadata.title, 'Headline only');
      expect(metadata.publishedAt, isNotNull);
    });

    test('ignores malformed JSON-LD blocks', () {
      final html =
          '<html><head><script type="application/ld+json">{oops}</script>'
          '</head><body><p>ok</p></body></html>';
      expect(JsonLdExtractor.extract(html), isNull);
    });
  });
}
