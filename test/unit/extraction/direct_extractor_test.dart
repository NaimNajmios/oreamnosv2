import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/services/extraction/direct_extractor.dart';
import 'package:oreamnos/data/services/extraction/html_fetcher.dart';

const _longBody = '''
Arsenal controlled the tempo from the opening whistle and carved out a string
of chances against a Chelsea side that looked unsure of its pressing triggers.

The midfield battle decided the contest, with the home side winning the second
balls and forcing turnovers in dangerous areas throughout the first half.

After the break the visitors changed shape, but the analysis of the tactical
battle remained the same: Arsenal found space between the lines at will.

Arteta praised the collective performance afterwards and refused to be drawn
into discussion about the title race, insisting the team was focused only on
the next fixture and on improving the details that decide tight matches.
''';

FetchedPage _page(String html) => FetchedPage(
  html: html,
  contentType: 'text/html; charset=utf-8',
  finalUri: Uri.parse('https://example.com/article'),
);

void main() {
  const extractor = DirectExtractor();

  group('DirectExtractor', () {
    test('keeps a form-wrapped article and the header inside it', () {
      final html =
          '''
<html><head><title>Arsenal analysis | Example</title></head>
<body><form id="aspnetForm"><article>
<header><h1>Arsenal analysis</h1><p>By Jane Doe</p></header>
<p>$_longBody</p>
</article></form></body></html>
''';
      final outcome = extractor.extract(
        _page(html),
        requestedUrl: 'https://example.com/article',
      );
      expect(outcome, isNotNull);
      expect(outcome!.article.text, contains('Arsenal analysis'));
      expect(outcome.article.text, contains('pressing triggers'));
      expect(outcome.article.failure, isNull);
      expect(outcome.isUsable, isTrue);
    });

    test('skips a related-story teaser and finds the main story', () {
      final html =
          '''
<html><head><title>Arsenal analysis</title></head><body>
<article><p>Related: Chelsea beat Brighton in a friendly.</p></article>
<article><h1>Arsenal analysis</h1><p>$_longBody</p></article>
</body></html>
''';
      final outcome = extractor.extract(
        _page(html),
        requestedUrl: 'https://example.com/article',
      );
      expect(outcome, isNotNull);
      expect(outcome!.article.text, contains('The midfield battle decided'));
      expect(outcome.isUsable, isTrue);
    });

    test('flags a Cloudflare challenge as unusable', () {
      const html = '''
<html><head><title>Just a moment...</title></head><body>
<div class="cf-browser-verification">Just a moment... Please enable
JavaScript and cookies to continue.</div></body></html>
''';
      final outcome = extractor.extract(
        _page(html),
        requestedUrl: 'https://example.com/article',
      );
      if (outcome != null) {
        expect(outcome.isUsable, isFalse);
      }
    });

    test('prefers a long JSON-LD articleBody and keeps its metadata', () {
      final body = _longBody.replaceAll('\n', ' ');
      final html =
          '''
<html><head>
<script type="application/ld+json">{"@type":"NewsArticle",
"headline":"Arsenal analysis","articleBody":"$body",
"author":{"name":"Jane Doe"}}</script>
</head><body><p>teaser</p></body></html>
''';
      final outcome = extractor.extract(
        _page(html),
        requestedUrl: 'https://example.com/article',
      );
      expect(outcome, isNotNull);
      expect(outcome!.method, 'jsonld');
      expect(outcome.article.author, 'Jane Doe');
      expect(outcome.isUsable, isTrue);
    });
  });
}
