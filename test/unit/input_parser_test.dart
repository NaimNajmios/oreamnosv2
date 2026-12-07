import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/services/input_parser.dart';
import 'package:oreamnos/domain/services/intent_classifier.dart';

void main() {
  group('InputParser', () {
    test('link at the end: text and link are split out', () {
      final parsed = InputParser.parse(
        'Arsenal won again, what a night https://www.bbc.com/sport/football/12345',
      );
      expect(parsed.link, 'https://www.bbc.com/sport/football/12345');
      expect(parsed.text, 'Arsenal won again, what a night');
      expect(parsed.hasTextWithLink, isTrue);
      expect(parsed.isPureLink, isFalse);
    });

    test('link at the start keeps the commentary after it', () {
      final parsed = InputParser.parse(
        'https://example.com/report Arsenal players react to the win',
      );
      expect(parsed.link, 'https://example.com/report');
      expect(parsed.text, 'Arsenal players react to the win');
    });

    test('link in the middle joins the surrounding text', () {
      final parsed = InputParser.parse(
        'Reaction to https://example.com/report from the captain',
      );
      expect(parsed.link, 'https://example.com/report');
      expect(parsed.text, 'Reaction to from the captain');
    });

    test('pure link has no text', () {
      final parsed = InputParser.parse('https://example.com/only-this');
      expect(parsed.isPureLink, isTrue);
      expect(parsed.text, isEmpty);
    });

    test('first valid link wins when several are present', () {
      final parsed = InputParser.parse(
        'see https://one.example.com/a and https://two.example.com/b please',
      );
      expect(parsed.link, 'https://one.example.com/a');
    });

    test('every distinct link is collected in order', () {
      final parsed = InputParser.parse(
        'first https://one.example.com/a then https://two.example.com/b and again https://one.example.com/a',
      );
      expect(parsed.links, [
        'https://one.example.com/a',
        'https://two.example.com/b',
      ]);
      expect(parsed.link, 'https://one.example.com/a');
      expect(parsed.text, 'first then and again');
    });

    test('findAllLinks returns all links or empty', () {
      expect(
        InputParser.findAllLinks(
          'x https://a.example.com/1 y https://b.example.com/2',
        ),
        ['https://a.example.com/1', 'https://b.example.com/2'],
      );
      expect(InputParser.findAllLinks('no links'), isEmpty);
    });

    test('appendLinkedContent puts original first, blocks after', () {
      final composed = ParsedInput.appendLinkedContent('my words', [
        (url: 'https://a.example.com/1', text: 'first body'),
        (url: 'https://b.example.com/2', text: 'second body'),
      ]);
      expect(
        composed,
        startsWith(
          'my words\n\n---\nLINKED CONTENT (https://a.example.com/1):',
        ),
      );
      expect(composed, contains('\nfirst body\n'));
      expect(
        composed.indexOf('LINKED CONTENT (https://b.example.com/2)'),
        greaterThan(composed.indexOf('first body')),
      );
    });

    test('trailing sentence punctuation is not swallowed into the link', () {
      final parsed = InputParser.parse('Read this: https://example.com/story.');
      expect(parsed.link, 'https://example.com/story');
      expect(parsed.text, contains('Read this'));
    });

    test('www. and bare domains are normalised with a scheme', () {
      expect(
        InputParser.parse('film https://www.bbc.com/x today').link,
        'https://www.bbc.com/x',
      );
      final bare = InputParser.parse('film bbc.com/sport/football today');
      expect(bare.link, 'https://bbc.com/sport/football');
      expect(bare.text, 'film today');
    });

    test('no link: text untouched, link null', () {
      final parsed = InputParser.parse('Just a match report with no links');
      expect(parsed.link, isNull);
      expect(parsed.text, 'Just a match report with no links');
      expect(parsed.hasLink, isFalse);
    });

    test('a plain word with a dot-like shape is not a link', () {
      // No host/authority form — must not be treated as a URL.
      final parsed = InputParser.parse('hello world');
      expect(parsed.link, isNull);
    });

    test('empty input', () {
      final parsed = InputParser.parse('   ');
      expect(parsed.link, isNull);
      expect(parsed.text, isEmpty);
    });

    test('composeTextWithLink labels both sections', () {
      final composed = ParsedInput.composeTextWithLink(
        userText: 'My take on this',
        linkedText: 'Article body text',
        linkedUrl: 'https://example.com/a',
      );
      expect(composed, contains('USER TEXT:'));
      expect(composed, contains('My take on this'));
      expect(composed, contains('LINKED ARTICLE (https://example.com/a):'));
      expect(composed, contains('Article body text'));
    });

    test('composeTextWithLink without linked text is the user text alone', () {
      expect(
        ParsedInput.composeTextWithLink(userText: 'only mine'),
        'only mine',
      );
    });

    test('short-link hosts are detected', () {
      expect(InputParser.isShortLink('https://t.co/abc123'), isTrue);
      expect(InputParser.isShortLink('https://bit.ly/xyz'), isTrue);
      expect(InputParser.isShortLink('https://www.bbc.com/sport/1'), isFalse);
      expect(InputParser.isShortLink('t.co/abc123'), isTrue);
    });
  });

  group('IntentClassifier', () {
    test('pure URL stays url', () {
      expect(
        IntentClassifier.classify('https://example.com/a'),
        InputIntent.url,
      );
    });

    test('text plus embedded link is textWithLink', () {
      expect(
        IntentClassifier.classify('my comment https://example.com/a'),
        InputIntent.textWithLink,
      );
      expect(
        IntentClassifier.classify('https://example.com/a my comment'),
        InputIntent.textWithLink,
      );
    });

    test('short text without a link stays shortQuery', () {
      expect(
        IntentClassifier.classify('Arsenal vs Chelsea preview'),
        InputIntent.shortQuery,
      );
    });

    test('long text without a link stays fullArticle', () {
      final long = 'word ' * 100;
      expect(IntentClassifier.classify(long), InputIntent.fullArticle);
    });

    test('findLink surfaces the embedded link', () {
      expect(
        IntentClassifier.findLink('see https://example.com/x now'),
        'https://example.com/x',
      );
      expect(IntentClassifier.findLink('no links here'), isNull);
    });
  });
}
