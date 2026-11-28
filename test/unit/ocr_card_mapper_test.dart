import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/services/football_ocr_parser.dart';
import 'package:oreamnos/domain/services/ocr_card_mapper.dart';

void main() {
  group('OcrCardMapper', () {
    test('map scoreline into detailed scoreboard fields', () {
      final candidates = FootballOcrParser.parseStructuredText(
        'JDT 2 - 1 Selangor\nPossession 58% 42%\nShots on target 7 4',
      );
      // Two stats make the parser suggest a comparison; force the richer
      // scoreboard template the same way the UI can.
      final mapped = OcrCardMapper.map(
        candidates,
        template: CardTemplate.detailedScoreboard,
      );

      expect(mapped.template, CardTemplate.detailedScoreboard);
      expect(mapped.json['homeTeam'], 'JDT');
      expect(mapped.json['awayTeam'], 'Selangor');
      expect(mapped.json['homeScore'], 2);
      expect(mapped.json['awayScore'], 1);
      expect(mapped.json['possession'], '58% / 42%');
      expect(mapped.json['shotsOnTarget'], '7 / 4');
      expect(mapped.json['matchStatus'], 'FT');
      expect(mapped.missingKeys, isEmpty);
    });

    test('builds comparison stats with a scoreline row', () {
      final candidates = FootballOcrParser.parseStructuredText(
        'JDT 2 - 1 Selangor\nPossession 58% 42%\nCorners 6 3',
      );
      final mapped = OcrCardMapper.map(candidates);
      expect(mapped.template, CardTemplate.matchStatsComparison);

      final stats = mapped.json['stats'] as List<dynamic>;
      expect(stats.length, 3);
      expect(stats.first['label'], 'Score');
      expect(stats.first['homeValue'], '2');
      expect(
        stats.any((s) => s['label'] == 'Possession' && s['awayValue'] == '42%'),
        isTrue,
      );
    });

    test('missing values stay as drafts, not fabricated numbers', () {
      final candidates = FootballOcrParser.parseStructuredText(
        'JDT 2 - 1 Selangor\nPossession 58%',
      );
      final mapped = OcrCardMapper.map(
        candidates,
        template: CardTemplate.matchStatsComparison,
      );
      final stats = mapped.json['stats'] as List<dynamic>;
      final possession = stats.firstWhere((s) => s['label'] == 'Possession');
      expect(possession['awayValue'], '?');
      expect(mapped.lowConfidenceKeys, contains('stats'));
    });

    test('enforces CardFieldRegistry caps via CardDataNormalizer', () {
      final candidates = FootballOcrParser.parseStructuredText(
        'JDT 2 - 1 Selangor',
      );
      final mapped = OcrCardMapper.map(
        candidates,
        template: CardTemplate.detailedScoreboard,
      );
      for (final entry in mapped.json.entries) {
        final value = entry.value;
        if (value is String) {
          expect(value.length, lessThanOrEqualTo(60), reason: entry.key);
        }
      }
    });

    test('standings candidates map to up to five rows', () {
      final candidates = FootballOcrParser.parseStructuredText(
        [
          'Liga Super',
          '1 JDT 22 18 3 1 55 12 57',
          '2 Selangor 22 14 5 3 44 20 47',
        ].join('\n'),
      );
      final mapped = OcrCardMapper.map(candidates);
      expect(mapped.template, CardTemplate.tableStandings);
      final rows = mapped.json['standings'] as List<dynamic>;
      expect(rows, hasLength(2));
      expect((rows.first as Map)['points'], 57);
    });
  });
}
