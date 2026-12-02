import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/services/extraction/quality_scorer.dart';

void main() {
  group('QualityScorer', () {
    test('rejects interstitial pages', () {
      expect(QualityScorer.isInterstitial('Just a moment...'), isTrue);
      expect(
        QualityScorer.isInterstitial('Please enable JavaScript to continue'),
        isTrue,
      );
      expect(QualityScorer.score('Just a moment...'), lessThan(0.1));
    });

    test('does not reject an article that merely mentions JavaScript', () {
      final text = 'Arsenal vs Chelsea ${'analysis ' * 60}JavaScript.';
      expect(QualityScorer.isInterstitial(text), isFalse);
    });

    test('short pages score below the gate', () {
      expect(QualityScorer.score('Short teaser text.'), lessThan(0.5));
    });

    test('long multi-paragraph prose with title overlap passes', () {
      final body = List.generate(
        8,
        (_) =>
            'Arsenal controlled the midfield '
            'and created several clear chances against Chelsea in London.'
            ' ${'tactical analysis ' * 4}',
      ).join('\n\n');
      final score = QualityScorer.score(
        body,
        title: 'Arsenal tactical analysis against Chelsea',
      );
      expect(score, greaterThan(0.5));
    });

    test('link-heavy pages are penalised', () {
      final body = 'Arsenal news and analysis. ${'word ' * 400}';
      final prose = QualityScorer.score(body, title: 'Arsenal news');
      final links = QualityScorer.score(body, linkDensity: 0.9);
      expect(links, lessThan(prose));
    });
  });
}
