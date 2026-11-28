import '../models/card_template.dart';
import 'card_data_normalizer.dart';
import 'football_ocr_parser.dart';

/// Result of turning raw OCR candidates into a normalizable CardData payload.
class OcrCardMapping {
  const OcrCardMapping({
    required this.template,
    required this.json,
    required this.missingKeys,
    required this.lowConfidenceKeys,
  });

  final CardTemplate template;
  final Map<String, dynamic> json;
  final Set<String> missingKeys;

  /// Template field keys whose value came from a low-confidence read. These
  /// are shown as a review warning in Studio Deck (never auto-published).
  final Set<String> lowConfidenceKeys;
}

/// Pure mapping layer: OCR candidates → template JSON → [CardDataNormalizer].
///
/// No network, no AI, no platform channel. The resulting payload goes through
/// the same field caps / alias / missing-field logic as an AI extraction.
class OcrCardMapper {
  const OcrCardMapper._();

  static OcrCardMapping map(
    OcrStatCandidates candidates, {
    CardTemplate? template,
  }) {
    final effective = template ?? candidates.templateHint;
    final json = _buildJson(effective, candidates);
    final normalized = CardDataNormalizer.normalize(effective, json);
    return OcrCardMapping(
      template: effective,
      json: normalized.json,
      missingKeys: normalized.missingKeys,
      lowConfidenceKeys: _lowConfidenceFields(effective, candidates),
    );
  }

  static Map<String, dynamic> _buildJson(
    CardTemplate template,
    OcrStatCandidates c,
  ) {
    switch (template) {
      case CardTemplate.matchStatsComparison:
        final stats = <Map<String, dynamic>>[];
        if (c.homeScore != null || c.awayScore != null) {
          stats.add({
            'label': 'Score',
            'homeValue': '${c.homeScore ?? '?'}',
            'awayValue': '${c.awayScore ?? '?'}',
          });
        }
        for (final stat in c.stats) {
          stats.add({
            'label': stat.label,
            'homeValue': stat.homeValue,
            'awayValue': stat.awayValue ?? '?',
          });
        }
        return {'homeTeam': c.homeTeam, 'awayTeam': c.awayTeam, 'stats': stats};

      case CardTemplate.detailedScoreboard:
        return {
          'homeTeam': c.homeTeam,
          'awayTeam': c.awayTeam,
          'homeScore': c.homeScore ?? 0,
          'awayScore': c.awayScore ?? 0,
          'competition': c.competition,
          'matchStatus': c.homeScore != null ? 'FT' : '',
          'possession': _pair('Possession', c, maxLength: 10),
          'shotsOnTarget': _pair('Shots on target', c, maxLength: 15),
          'corners': _pair('Corners', c, maxLength: 10),
          'fouls': _pair('Fouls', c, maxLength: 10),
          'yellowCards': _pair('Yellow cards', c, maxLength: 10),
          'redCards': _pair('Red cards', c, maxLength: 10),
        };

      case CardTemplate.startingXI:
        return {
          'teamName': c.teamName,
          'formation': c.formation,
          'starters': [
            for (final player in c.starters.take(11))
              {'number': player.number, 'name': player.name},
          ],
          'subs': [
            for (final player in c.subs.take(7))
              {'number': player.number, 'name': player.name},
          ],
          'manager': '',
        };

      case CardTemplate.tableStandings:
        return {
          'leagueName': c.leagueName,
          'matchday': '',
          'standings': [
            for (final row in c.standings.take(5))
              {
                'position': row.position,
                'teamName': row.teamName,
                'played': row.played,
                'won': row.won,
                'drawn': row.drawn,
                'lost': row.lost,
                'points': row.points,
                'form': row.form,
              },
          ],
          'highlightedTeam': '',
        };

      case CardTemplate.freeform:
      default:
        final lines = c.rawText
            .replaceAll('\r', '')
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList();
        return {
          'headline': lines.isEmpty ? '' : lines.first,
          'subtext': lines.length < 2 ? '' : lines.sublist(1).join(' '),
          'microStat': c.formation,
        };
    }
  }

  static String _pair(
    String label,
    OcrStatCandidates c, {
    required int maxLength,
  }) {
    final stat = c.stats.where((s) => s.label == label).firstOrNull;
    if (stat == null) return '';
    final away = stat.awayValue;
    final value = away == null ? stat.homeValue : '${stat.homeValue} / $away';
    return value.length > maxLength ? value.substring(0, maxLength) : value;
  }

  static Set<String> _lowConfidenceFields(
    CardTemplate template,
    OcrStatCandidates c,
  ) {
    final low = <String>{};
    bool has(String prefix) =>
        c.lowConfidenceKeys.any((k) => k.startsWith(prefix));

    if (has('score') || (c.homeScore == null) != (c.awayScore == null)) {
      if (template == CardTemplate.matchStatsComparison) {
        low.add('stats');
      } else if (template == CardTemplate.detailedScoreboard) {
        low.addAll({'homeScore', 'awayScore'});
      }
    }
    if (has('homeTeam')) low.add('homeTeam');
    if (has('awayTeam')) low.add('awayTeam');
    if (has('formation')) low.add('formation');
    if (has('lineup:')) low.add('starters');

    for (final stat in c.stats) {
      final flagged =
          stat.isAmbiguous ||
          c.lowConfidenceKeys.any((k) => k.startsWith('stat:${stat.label}'));
      if (!flagged) continue;
      switch (template) {
        case CardTemplate.matchStatsComparison:
          low.add('stats');
        case CardTemplate.detailedScoreboard:
          switch (stat.label) {
            case 'Possession':
              low.add('possession');
            case 'Shots on target':
              low.add('shotsOnTarget');
            case 'Corners':
              low.add('corners');
            case 'Fouls':
              low.add('fouls');
            case 'Yellow cards':
              low.add('yellowCards');
            case 'Red cards':
              low.add('redCards');
          }
        default:
          break;
      }
    }
    return low;
  }
}
