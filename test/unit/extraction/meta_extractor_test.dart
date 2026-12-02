import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/services/extraction/meta_extractor.dart';

void main() {
  group('MetaExtractor', () {
    test('reads Open Graph, article tags, canonical URL and language', () {
      const html = '''
<html lang="ms">
<head>
  <title>Arsenal beat Chelsea | BBC Sport</title>
  <meta property="og:title" content="Arsenal beat Chelsea" />
  <meta name="description" content="Match report from London." />
  <meta property="og:image" content="https://example.com/og.jpg" />
  <meta property="article:published_time" content="2026-11-27T10:00:00Z" />
  <meta property="article:author" content="Jane Doe" />
  <meta property="og:site_name" content="BBC Sport" />
  <link rel="canonical" href="https://www.bbc.com/sport/football/123" />
</head><body></body></html>
''';
      final meta = MetaExtractor.extract(html);
      expect(meta.title, 'Arsenal beat Chelsea');
      expect(meta.description, 'Match report from London.');
      expect(meta.imageUrl, 'https://example.com/og.jpg');
      expect(meta.author, 'Jane Doe');
      expect(meta.siteName, 'BBC Sport');
      expect(meta.language, 'ms');
      expect(meta.canonicalUrl, 'https://www.bbc.com/sport/football/123');
      expect(meta.publishedAt?.toUtc().hour, 10);
    });

    test('falls back to document title when og:title is absent', () {
      const html = '<html><head><title>Plain title</title></head></html>';
      expect(MetaExtractor.extract(html).title, 'Plain title');
    });

    test('returns empty metadata for malformed HTML', () {
      expect(MetaExtractor.extract('').title, isNull);
    });
  });
}
