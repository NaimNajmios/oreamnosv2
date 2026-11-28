import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/ocr_line.dart';
import 'package:oreamnos/domain/services/football_ocr_parser.dart';

void main() {
  group('FootballOcrParser.formatForPrompt (legacy)', () {
    test('normalizes scores', () {
      expect(
        FootballOcrParser.formatForPrompt('JDT 2 - 1 Selangor'),
        contains('2-1'),
      );
      expect(FootballOcrParser.formatForPrompt('Score 3 : 0'), contains('3-0'));
    });

    test('preserves paragraph breaks', () {
      const raw = 'First para line one\nSecond line\n\nSecond para';
      final out = FootballOcrParser.formatForPrompt(raw);
      expect(out.split('\n\n').length, 2);
    });

    test('empty input returns empty', () {
      expect(FootballOcrParser.formatForPrompt('   '), isEmpty);
    });

    test('normalizes pipes', () {
      expect(
        FootballOcrParser.formatForPrompt('Team | P | W'),
        contains('Team | P | W'),
      );
    });

    test('header mode keeps every non-stat line for the caption pipeline', () {
      final out = FootballOcrParser.formatForPrompt(
        'Transfer alert\nStriker signs today',
        addHeader: true,
      );
      expect(out, contains('[Extracted from screenshot]'));
      expect(out, contains('Transfer alert'));
      expect(out, contains('Striker signs today'));
    });
  });

  group('FootballOcrParser.parseStructured', () {
    test('parses an inline scoreline into teams and scores', () {
      final result = FootballOcrParser.parseStructuredText(
        'JDT 2 - 1 Selangor',
      );
      expect(result.homeTeam, 'JDT');
      expect(result.awayTeam, 'Selangor');
      expect(result.homeScore, 2);
      expect(result.awayScore, 1);
      expect(result.templateHint, CardTemplate.detailedScoreboard);
    });

    test('parses two stat rows and suggests a comparison card', () {
      final result = FootballOcrParser.parseStructured([
        OcrLine(
          text: 'Possession 58% 42%',
          box: const OcrBox(0, 0, 300, 30),
          confidence: 0.95,
        ),
        OcrLine(
          text: 'Shots on target 7 4',
          box: const OcrBox(0, 40, 300, 70),
          confidence: 0.92,
        ),
      ]);
      expect(result.stats.length, 2);
      expect(result.stats.first.label, 'Possession');
      expect(result.stats.first.homeValue, '58%');
      expect(result.stats.first.awayValue, '42%');
      expect(result.templateHint, CardTemplate.matchStatsComparison);
      expect(result.isAmbiguous('Possession'), isFalse);
    });

    test('a single value without a partner is flagged as ambiguous', () {
      final result = FootballOcrParser.parseStructuredText('Possession 58%');
      expect(result.stats, hasLength(1));
      expect(result.stats.first.isAmbiguous, isTrue);
      expect(
        result.lowConfidenceKeys.any((k) => k.startsWith('stat:Possession')),
        isTrue,
      );
    });

    test('rejects impossible possession values', () {
      final result = FootballOcrParser.parseStructuredText(
        'Possession 158% 42%',
      );
      expect(
        result.lowConfidenceKeys.contains('stat:Possession:range'),
        isTrue,
      );
    });

    test('low-confidence OCR lines are flagged, not asserted', () {
      final result = FootballOcrParser.parseStructured([
        OcrLine(
          text: 'Corners 8 3',
          confidence: OcrLine.lowConfidenceThreshold - 0.1,
        ),
        OcrLine(
          text: 'Fouls 12 9',
          confidence: OcrLine.lowConfidenceThreshold - 0.1,
        ),
      ]);
      expect(result.stats.length, 2);
      expect(result.stats.every((s) => s.isAmbiguous), isTrue);
    });

    test('detects league table rows', () {
      final result = FootballOcrParser.parseStructuredText(
        [
          'Liga Super',
          '1 JDT 22 18 3 1 55 12 57',
          '2 Selangor 22 14 5 3 44 20 47',
        ].join('\n'),
      );
      expect(result.templateHint, CardTemplate.tableStandings);
      expect(result.standings.length, 2);
      expect(result.standings.first.teamName, 'JDT');
      expect(result.standings.first.points, 57);
    });

    test('detects a starting XI block', () {
      final result = FootballOcrParser.parseStructuredText(
        [
          'JDT',
          'Starting XI',
          '4-3-3',
          '1 Syamer',
          '2 Heberty',
          '3 Shahril',
          '4 Afiq',
          '5 Synn',
          '6 Hazwan',
          '7 Safawi',
          '8 Bergson',
          '9 Fadhli',
          '10 Arif',
        ].join('\n'),
      );
      expect(result.templateHint, CardTemplate.startingXI);
      expect(result.formation, '4-3-3');
      expect(result.starters.length, greaterThanOrEqualTo(7));
    });

    test('empty input produces no candidates', () {
      expect(FootballOcrParser.parseStructuredText('   \n').isEmpty, isTrue);
    });
  });
}
