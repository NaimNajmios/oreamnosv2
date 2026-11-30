import '../models/card_template.dart';
import '../models/ocr_line.dart';
import 'kickoff_time_normalizer.dart';

/// Minimal port of Android `FootballOcrParser.formatForPrompt` (project_context 22471).
///
/// Normalizes raw MLKit text before it enters LLM prompts:
/// - Collapses intra-paragraph whitespace while preserving paragraph breaks (`\n\n`).
/// - Normalizes scores like `2 - 1` → `2-1`, `2 : 1` → `2-1`.
/// - Tidies fixture separators and table pipes.
/// - Trims and dedupes empty lines.
class FootballOcrParser {
  static String formatForPrompt(
    String rawText, {
    bool addHeader = false,
    bool convertTimes = false,
  }) {
    if (rawText.trim().isEmpty) return '';
    var text = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

    // Broadcast graphics use several dash glyphs for scorelines. Normalize
    // all of them (including the Unicode minus) before any regex sees them.
    if (convertTimes) {
      text = KickoffTimeNormalizer.normalizeForPrompt(text);
    }
    text = text.replaceAll(RegExp(r'[\u2212\u2013\u2014\u2010\u2011]'), '-');
    // Negative lookarounds keep clock times like `20:00` intact — only
    // isolated digits on both sides are a scoreline separator.
    text = text.replaceAllMapped(
      RegExp(r'(?<!\d)(\d)\s*[-:]\s*(\d)(?!\d)'),
      (m) => '${m.group(1)}-${m.group(2)}',
    );

    // Normalize fixture "vs" / "v." → "vs"
    text = text.replaceAll(RegExp(r'\b[vV]\.\s*\b'), 'vs ');
    text = text.replaceAll(RegExp(r'\bVS\b'), 'vs');

    // Collapse table pipes with spaces: "Team | P | W" → "Team | P | W" (normalize spaces around |)
    text = text.replaceAllMapped(RegExp(r'\s*\|\s*'), (m) => ' | ');

    if (addHeader) {
      final lines = text.split('\n');
      final out = <String>['[Extracted from screenshot]', '---'];
      String? previous;
      for (final line in lines) {
        final t = line.trim();
        if (_isNoiseLine(t) || t == previous) continue;
        previous = t;
        if (RegExp(r'\d\s*-\s*\d').hasMatch(t)) {
          out.add('MATCH RESULT: $t');
          continue;
        }
        final label = _detectStatLabel(t);
        if (label != null) {
          out.add('$label: ${_extractNum(t)}');
        } else {
          out.add(t);
        }
      }
      return out.join('\n');
    }

    // Paragraph handling: split on blank lines, clean each, rejoin
    final paras = text.split(RegExp(r'\n\s*\n'));
    final cleaned = <String>[];
    for (final p in paras) {
      // Collapse spaces/tabs, but keep single spaces
      var c = p.replaceAll(RegExp(r'[ \t]+'), ' ');
      // Replace single newlines with space
      c = c.replaceAll(RegExp(r'\n\s*'), ' ').trim();
      if (_isNoiseLine(c) || cleaned.isNotEmpty && cleaned.last == c) {
        continue;
      }
      cleaned.add(c);
    }
    if (cleaned.isEmpty) return text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.join('\n\n').trim();
  }

  static String? _detectStatLabel(String line) {
    final l = line.toLowerCase();
    if (l.contains('goal')) return 'GOALS';
    if (l.contains('assist')) return 'ASSISTS';
    if (l.contains('rating')) return 'RATING';
    if (l.contains('pass') && l.contains('%')) return 'PASS ACCURACY';
    if (l.contains('tackle')) return 'TACKLES';
    if (l.contains('save')) return 'SAVES';
    if (l.contains('yellow')) return 'YELLOW CARDS';
    if (l.contains('red')) return 'RED CARDS';
    return null;
  }

  static String _extractNum(String line) {
    final m = RegExp(r'\d+(\.\d+)?%?').firstMatch(line);
    return m?.group(0) ?? line;
  }

  /// Decoration from broadcast scoreboard graphics (divider rules, stray
  /// bullets, repeated symbols) carries no information and only burns prompt
  /// tokens. Keep single-character digits/words — those can be a stat value.
  static bool _isNoiseLine(String line) {
    final t = line.trim();
    if (t.isEmpty) return true;
    if (RegExp(r'^[\W_]+$').hasMatch(t)) return true;
    if (RegExp(r'^(.)\1{3,}$').hasMatch(t)) return true;
    return false;
  }

  // ---------------------------------------------------------------------------
  // Structured football stat extraction (local OCR → CardData drafts)
  // ---------------------------------------------------------------------------

  /// Dash scores allow 1-2 digit sides; a colon is only a separator between
  /// single digits, so a clock time like `20:00` is never read as 20-0.
  static final RegExp _scoreRx = RegExp(
    r'(?<!\d)(\d{1,2})\s*[-–—−]\s*(\d{1,2})(?!\d)'
    r'|(?<!\d)(\d)\s*:\s*(\d)(?!\d)',
  );
  static final RegExp _numberRx = RegExp(r'\d+(?:\.\d+)?%?');
  static final RegExp _formationRx = RegExp(
    r'^\s*(\d)-(\d)-(\d)(?:-(\d))?\s*$',
  );
  static final RegExp _lineupPlayerRx = RegExp(
    r"^\s*(\d{1,2})\s+([A-Za-z][A-Za-z .'\-]{2,30})\s*$",
  );
  static final RegExp _formRx = RegExp(r'\b[WDL]{4,5}\b');

  /// Label detection is ordered: the most specific phrase must win (e.g.
  /// "Shots on target" before "Shots").
  static const List<MapEntry<String, List<String>>> _statLabels = [
    MapEntry('Shots on target', [
      'shots on target',
      'shots on goal',
      'on target',
    ]),
    MapEntry('Possession', ['possession', 'poss']),
    MapEntry('Pass accuracy', ['pass accuracy', 'passing accuracy', 'passes']),
    MapEntry('Expected goals', ['expected goals', ' xg', 'xg ']),
    MapEntry('Corners', ['corner']),
    MapEntry('Fouls', ['foul']),
    MapEntry('Yellow cards', ['yellow']),
    MapEntry('Red cards', ['red card', 'reds']),
    MapEntry('Saves', ['saves', 'save']),
    MapEntry('Offsides', ['offside']),
    MapEntry('Shots', ['shots', 'shot']),
  ];

  /// Convenience for raw-text engines/tests: each physical line becomes an
  /// [OcrLine] without box information.
  static OcrStatCandidates parseStructuredText(String rawText) =>
      parseStructured(
        rawText
            .replaceAll('\r\n', '\n')
            .replaceAll('\r', '\n')
            .split('\n')
            .map((t) => OcrLine(text: t.trim()))
            .where((line) => line.text.isNotEmpty),
        rawText: rawText,
      );

  /// Parses structured OCR lines into football stat candidates.
  ///
  /// Every value is a *draft*: ambiguous columns, missing partners and low
  /// confidence lines are flagged in [OcrStatCandidates.lowConfidenceKeys] so
  /// the UI can demand review instead of publishing a misread number.
  static OcrStatCandidates parseStructured(
    Iterable<OcrLine> source, {
    String? rawText,
  }) {
    final lines = source
        .map(
          (line) => OcrLine(
            text: _clean(line.text),
            box: line.box,
            confidence: line.confidence,
          ),
        )
        .where((line) => line.text.isNotEmpty)
        .toList(growable: false);

    var homeTeam = '';
    var awayTeam = '';
    var teamName = '';
    var leagueName = '';
    var competition = '';
    var formation = '';
    int? homeScore;
    int? awayScore;
    final low = <String>{};

    final scoreIndex = lines.indexWhere((l) => _scoreRx.hasMatch(l.text));
    if (scoreIndex >= 0) {
      final line = lines[scoreIndex];
      final match = _scoreRx.firstMatch(line.text)!;
      homeScore = int.tryParse(match.group(1) ?? match.group(3) ?? '');
      awayScore = int.tryParse(match.group(2) ?? match.group(4) ?? '');
      var before = _cleanTeam(line.text.substring(0, match.start));
      var after = _cleanTeam(line.text.substring(match.end));
      if (before.isEmpty || after.isEmpty) {
        final neighbours = _teamsAroundScore(lines, scoreIndex, line);
        if (before.isEmpty) before = neighbours.$1;
        if (after.isEmpty) after = neighbours.$2;
      }
      homeTeam = before;
      awayTeam = after;
      if (line.isLowConfidence) low.add('score');
    }

    // Competition / league hint (broadcast graphics usually print it above
    // the scoreline).
    for (final line in lines) {
      final t = line.text;
      if (t.length < 35 &&
          (t.toLowerCase().contains('league') ||
              t.toLowerCase().contains('cup') ||
              t.toLowerCase().contains('super') ||
              t.toLowerCase().contains('premier'))) {
        competition = t;
        leagueName = t;
        break;
      }
    }

    final stats = <OcrComparisonStat>[];
    for (final line in lines) {
      final label = _labelFor(line.text);
      if (label == null) continue;
      final values = _numbers(line.text);
      if (values.isEmpty) continue;

      var home = values.first;
      String? away;
      var confidence = line.confidence ?? 1.0;

      if (values.length >= 2) {
        away = values[1];
      } else {
        final partner = _sameRowNumber(lines, line);
        if (partner != null) {
          final partnerValue = _numbers(partner.text).first;
          final partnerLeft =
              partner.box != null &&
              line.box != null &&
              partner.box!.centerX < line.box!.centerX;
          home = partnerLeft ? partnerValue : values.first;
          away = partnerLeft ? values.first : partnerValue;
          if (partner.isLowConfidence) {
            confidence = confidence < OcrLine.lowConfidenceThreshold
                ? confidence
                : OcrLine.lowConfidenceThreshold - 0.01;
          }
        } else {
          low.add('stat:$label:away');
          confidence = confidence < OcrLine.lowConfidenceThreshold
              ? confidence
              : OcrLine.lowConfidenceThreshold - 0.01;
        }
      }

      if (label == 'Possession') {
        final homeNum = double.tryParse(home.replaceAll('%', ''));
        final awayNum = away == null
            ? null
            : double.tryParse(away.replaceAll('%', ''));
        if ((homeNum != null && (homeNum < 0 || homeNum > 100)) ||
            (awayNum != null && (awayNum < 0 || awayNum > 100))) {
          confidence = OcrLine.lowConfidenceThreshold - 0.01;
          low.add('stat:$label:range');
        }
      }

      if (line.isLowConfidence) low.add('stat:$label');
      stats.add(
        OcrComparisonStat(
          label: label,
          homeValue: home,
          awayValue: away,
          confidence: confidence,
        ),
      );
    }

    final standings = <OcrStandingRow>[];
    final starters = <OcrLineupPlayer>[];
    final subs = <OcrLineupPlayer>[];
    var lineupMode = 0; // 0 = none, 1 = starters, 2 = subs

    for (final line in lines) {
      final t = line.text;
      final lower = t.toLowerCase();

      final standing = _standingRow(t);
      if (standing != null) {
        standings.add(standing);
        continue;
      }

      final formationMatch = _formationRx.firstMatch(t);
      if (formationMatch != null) {
        formation = formationMatch.group(0)!.trim();
        continue;
      }

      if (lower.contains('starting xi') ||
          lower.contains('start xi') ||
          lower == 'xi' ||
          lower.contains('lineup')) {
        lineupMode = 1;
        continue;
      }
      if (lower.contains('substitute') ||
          lower.contains('subs') ||
          lower == 'bench') {
        lineupMode = 2;
        continue;
      }

      if (lineupMode != 0) {
        final playerMatch = _lineupPlayerRx.firstMatch(t);
        if (playerMatch != null) {
          final player = OcrLineupPlayer(
            number: playerMatch.group(1)!,
            name: playerMatch.group(2)!.trim(),
            confidence: line.confidence ?? 1.0,
          );
          (lineupMode == 1 ? starters : subs).add(player);
          if (line.isLowConfidence) low.add('lineup:${player.number}');
          continue;
        }
      }

      if (teamName.isEmpty &&
          t.length >= 3 &&
          t.length <= 30 &&
          !_numberRx.hasMatch(t) &&
          (t.contains('FC') ||
              t.contains('United') ||
              t.contains('City') ||
              t.contains('Club'))) {
        teamName = t;
      }
    }

    if (standings.length >= 2) {
      leagueName = leagueName.isNotEmpty ? leagueName : competition;
    }
    if (starters.isEmpty && formation.isNotEmpty) low.add('formation');
    if (homeTeam.isEmpty && scoreIndex >= 0) low.add('homeTeam');
    if (awayTeam.isEmpty && scoreIndex >= 0) low.add('awayTeam');

    final hint = _suggestTemplate(
      standings: standings,
      starters: starters,
      stats: stats,
      hasScore: homeScore != null || awayScore != null,
    );

    return OcrStatCandidates(
      templateHint: hint,
      homeTeam: homeTeam,
      awayTeam: awayTeam,
      teamName: teamName.isNotEmpty
          ? teamName
          : (homeTeam.isNotEmpty ? homeTeam : ''),
      leagueName: leagueName,
      competition: competition,
      formation: formation,
      homeScore: homeScore,
      awayScore: awayScore,
      stats: stats,
      standings: standings,
      starters: starters,
      subs: subs,
      lowConfidenceKeys: low,
      sourceLines: lines,
      rawText: rawText ?? lines.map((l) => l.text).join('\n'),
    );
  }

  static CardTemplate _suggestTemplate({
    required List<OcrStandingRow> standings,
    required List<OcrLineupPlayer> starters,
    required List<OcrComparisonStat> stats,
    required bool hasScore,
  }) {
    if (standings.length >= 2) return CardTemplate.tableStandings;
    if (starters.length >= 7 || (starters.isNotEmpty && stats.isEmpty)) {
      return CardTemplate.startingXI;
    }
    if (stats.length >= 2) return CardTemplate.matchStatsComparison;
    if (hasScore) return CardTemplate.detailedScoreboard;
    return CardTemplate.freeform;
  }

  static String _clean(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _cleanTeam(String raw) {
    var s = _clean(raw).replaceAll(RegExp(r'^\|(?!\|)'), '').trim();
    for (final prefix in [
      'FT',
      'Full Time',
      'HT',
      'Half Time',
      'Score',
      'Result',
      'vs',
      'v ',
    ]) {
      if (s.toLowerCase().startsWith(prefix.toLowerCase())) {
        s = s.substring(prefix.length).trim();
      }
    }
    s = s.replaceAll(RegExp(r'^[-:–—\s]+'), '').trim();
    if (s.length > 30) s = s.substring(0, 30).trim();
    return s;
  }

  static (String, String) _teamsAroundScore(
    List<OcrLine> lines,
    int scoreIndex,
    OcrLine scoreLine,
  ) {
    String? above;
    String? below;
    String? left;
    String? right;

    for (var i = scoreIndex - 1; i >= 0 && i >= scoreIndex - 3; i--) {
      final candidate = lines[i];
      if (!_numberRx.hasMatch(candidate.text) &&
          candidate.text.length >= 3 &&
          candidate.text.length <= 30) {
        above = candidate.text;
        break;
      }
    }
    for (var i = scoreIndex + 1; i < lines.length && i <= scoreIndex + 3; i++) {
      final candidate = lines[i];
      if (!_numberRx.hasMatch(candidate.text) &&
          candidate.text.length >= 3 &&
          candidate.text.length <= 30) {
        below = candidate.text;
        break;
      }
    }

    if (scoreLine.box != null) {
      for (final candidate in lines) {
        if (candidate.box == null ||
            candidate.box!.sameRow(scoreLine.box!) == false) {
          continue;
        }
        if (_numberRx.hasMatch(candidate.text) ||
            candidate.text.length < 3 ||
            candidate.text.length > 30) {
          continue;
        }
        if (candidate.box!.centerX < scoreLine.box!.centerX) {
          left ??= candidate.text;
        } else {
          right ??= candidate.text;
        }
      }
    }

    return (left ?? above ?? '', right ?? below ?? '');
  }

  static String? _labelFor(String line) {
    final lower = ' ${line.toLowerCase().trim()} ';
    for (final entry in _statLabels) {
      for (final phrase in entry.value) {
        if (lower.contains(phrase)) return entry.key;
      }
    }
    return null;
  }

  static List<String> _numbers(String text) =>
      _numberRx.allMatches(text).map((m) => m.group(0)!).toList();

  static OcrLine? _sameRowNumber(List<OcrLine> lines, OcrLine line) {
    if (line.box == null) return null;
    for (final candidate in lines) {
      if (candidate == line || candidate.box == null) continue;
      if (!candidate.box!.sameRow(line.box!)) continue;
      final values = _numbers(candidate.text);
      if (values.length == 1 &&
          candidate.text.replaceAll(_numberRx, '').trim().isEmpty) {
        return candidate;
      }
    }
    return null;
  }

  static OcrStandingRow? _standingRow(String text) {
    final parts = text
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length < 7 || parts.length > 12) return null;
    final position = int.tryParse(parts[0]);
    if (position == null || position < 1 || position > 30) return null;
    final team = parts[1];
    if (!RegExp(r'[A-Za-z]').hasMatch(team)) return null;

    final numbers = <int>[];
    for (var i = 2; i < parts.length; i++) {
      final value = int.tryParse(parts[i].replaceAll('%', ''));
      if (value == null) continue;
      numbers.add(value);
    }
    if (numbers.length < 5) return null;

    final formMatch = _formRx.firstMatch(text);
    return OcrStandingRow(
      position: position,
      teamName: team,
      played: numbers[0],
      won: numbers.length > 1 ? numbers[1] : 0,
      drawn: numbers.length > 2 ? numbers[2] : 0,
      lost: numbers.length > 3 ? numbers[3] : 0,
      points: numbers.last,
      form: formMatch?.group(0) ?? '',
    );
  }
}

/// One `label / home / away` comparison read from the image.
class OcrComparisonStat {
  const OcrComparisonStat({
    required this.label,
    required this.homeValue,
    required this.awayValue,
    this.confidence = 1.0,
  });

  final String label;
  final String homeValue;
  final String? awayValue;
  final double confidence;

  bool get isAmbiguous =>
      awayValue == null || confidence < OcrLine.lowConfidenceThreshold;
}

/// One row of a league table.
class OcrStandingRow {
  const OcrStandingRow({
    required this.position,
    required this.teamName,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.points,
    this.form = '',
    this.confidence = 1.0,
  });

  final int position;
  final String teamName;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int points;
  final String form;
  final double confidence;
}

/// One shirt number + player name from a lineup graphic.
class OcrLineupPlayer {
  const OcrLineupPlayer({
    required this.number,
    required this.name,
    this.confidence = 1.0,
  });

  final String number;
  final String name;
  final double confidence;
}

/// Structured output of [FootballOcrParser.parseStructured].
class OcrStatCandidates {
  const OcrStatCandidates({
    required this.templateHint,
    required this.homeTeam,
    required this.awayTeam,
    required this.teamName,
    required this.leagueName,
    required this.competition,
    required this.formation,
    required this.homeScore,
    required this.awayScore,
    required this.stats,
    required this.standings,
    required this.starters,
    required this.subs,
    required this.lowConfidenceKeys,
    required this.sourceLines,
    required this.rawText,
  });

  final CardTemplate templateHint;
  final String homeTeam;
  final String awayTeam;
  final String teamName;
  final String leagueName;
  final String competition;
  final String formation;
  final int? homeScore;
  final int? awayScore;
  final List<OcrComparisonStat> stats;
  final List<OcrStandingRow> standings;
  final List<OcrLineupPlayer> starters;
  final List<OcrLineupPlayer> subs;
  final Set<String> lowConfidenceKeys;
  final List<OcrLine> sourceLines;
  final String rawText;

  /// True when any candidate for [label] needs human confirmation.
  bool isAmbiguous(String label) =>
      stats.where((s) => s.label == label).any((s) => s.isAmbiguous);

  bool get isEmpty =>
      homeTeam.isEmpty &&
      awayTeam.isEmpty &&
      stats.isEmpty &&
      standings.isEmpty &&
      starters.isEmpty &&
      homeScore == null &&
      awayScore == null;
}
