import '../models/card_brief.dart';
import '../models/card_template.dart';

/// How a classification was produced.
enum CardClassificationSource { heuristic, ai, fallback }

/// Result of template classification for one brief.
class CardTemplateClassification {
  final CardTemplate template;

  /// 0–1 confidence. Heuristics are indicative; AI classifications carry
  /// the model-reported confidence clamped to this range.
  final double confidence;
  final CardClassificationSource source;

  const CardTemplateClassification({
    required this.template,
    required this.confidence,
    required this.source,
  });

  @override
  String toString() =>
      'CardTemplateClassification(${template.name}, $confidence, ${source.name})';
}

/// Deterministic, zero-cost template classifier.
///
/// Scores Malay/English keyword and pattern signals in the generated post
/// (headline + hook + body head). Strong structural patterns (a scoreline
/// with “full time”, a transfer fee, a formation string) outweigh plain
/// keyword mentions. Returns null when nothing recognisable is present —
/// callers then fall back to the configured AI classifier.
///
/// `freeform` is deliberately never produced: it is a manual escape hatch.
abstract final class CardTemplateClassifier {
  /// Confidence at/above which the heuristic result is accepted without
  /// spending an AI call.
  static const double acceptThreshold = 0.60;

  /// AI classifications below this are treated as weak evidence and only
  /// used when nothing better exists.
  static const double aiAcceptThreshold = 0.50;

  static CardTemplateClassification? classifyHeuristic(CardBrief brief) {
    final text = _classifierText(brief);
    if (text.trim().isEmpty) return null;
    final lower = text.toLowerCase();

    final scores = <CardTemplate, double>{};
    void add(CardTemplate template, double points) {
      scores[template] = (scores[template] ?? 0) + points;
    }

    bool has(Iterable<String> words) => words.any(lower.contains);
    bool rx(RegExp pattern) => pattern.hasMatch(lower);

    final scorePattern = rx(RegExp(r'\b\d{1,2}\s*[-–—]\s*\d{1,2}\b'));
    final minutePattern = rx(
      RegExp(r"\b\d{1,3}(?:\+\d{1,2})?\s*(?:'|\bmin\b)"),
    );
    final formationPattern = rx(RegExp(r'\b\d-\d-\d(?:-\d)?\b'));
    final feePattern = rx(RegExp(r'(?:€|£|rm|usd)\s*\d'));

    // --- Match results & moments (specific patterns first) ---
    if (scorePattern &&
        has(['full time', 'full-time', 'penuh masa', 'tamat', 'keputusan'])) {
      add(CardTemplate.detailedScoreboard, 5);
    }
    if (has(['possession', 'penguasaan bola']) &&
        has(['shots', 'percubaan', 'corners', 'penjuru'])) {
      add(CardTemplate.matchStatsComparison, 4);
    }
    if (rx(
      RegExp(
        r'\bplayer of the match\b|\bman of the match\b|pemain terbaik perlawanan|\bpotm\b',
      ),
    )) {
      add(CardTemplate.playerOfTheMatch, 5);
    }
    if (minutePattern &&
        has(['goal', 'gol', 'jaring', 'hat-trick', 'hat trick'])) {
      add(CardTemplate.goal, 4);
    }
    if (has([
      'substitution',
      'diganti',
      'masuk menggantikan',
      'pemain gantian',
    ])) {
      add(CardTemplate.substitution, 5);
    }
    if (has(['full time', 'full-time', 'penuh masa'])) {
      add(CardTemplate.fullTime, 3);
    }

    // --- Transfers & announcements ---
    if (feePattern) add(CardTemplate.transferNews, 5);
    if (has(['transfer', 'perpindahan', 'pindah ke', 'move to'])) {
      add(CardTemplate.transferNews, 3);
    }
    if (has([
      'menandatangani',
      'signs for',
      'signed for',
      'sah menyertai',
      'has signed',
    ])) {
      add(CardTemplate.signing, 4);
    }
    if (has([
      'jersi baharu',
      'new kit',
      'kit launch',
      'melancarkan jersi',
      'kit reveal',
    ])) {
      add(CardTemplate.kitReveal, 5);
    }
    if (has(['hari jadi', 'ulang tahun kelahirannya', 'birthday'])) {
      add(CardTemplate.birthday, 4);
    }
    if (rx(RegExp(r'\bturns?\s+\d+\b|mencapai usia \d+'))) {
      add(CardTemplate.birthday, 3);
    }
    if (has(['penampilan ke-', 'caps for', 'appearances for', 'cap ke-'])) {
      add(CardTemplate.milestone, 4);
    }

    // --- Squad / availability ---
    if (has([
      'kesebelasan',
      'starting xi',
      'lineup',
      'barisan pertama',
      'senarai pemain utama',
    ])) {
      add(CardTemplate.startingXI, 5);
    }
    if (formationPattern) add(CardTemplate.startingXI, 4);
    if (has([
      'cedera',
      'injury',
      'injured',
      'doubtful',
      'surgeri',
      'surgery',
    ])) {
      add(CardTemplate.injuryReport, 4);
    }
    if (rx(RegExp(r'\bacl\b|ligamen'))) add(CardTemplate.injuryReport, 5);
    if (has([
      'kontrak tamat',
      'kontrak berakhir',
      'expiring contract',
      'free agent',
      'ejen bebas',
    ])) {
      add(CardTemplate.contractExpiry, 5);
    }

    // --- League / history ---
    if (has([
      'kedudukan liga',
      'jadual liga',
      'league standings',
      'league table',
      'tangga liga',
    ])) {
      add(CardTemplate.tableStandings, 5);
    }
    if (has([
      'on this day',
      'hari ini dalam sejarah',
      'pada hari ini dalam sejarah',
    ])) {
      add(CardTemplate.onThisDay, 5);
    }
    if (has(['head-to-head', 'head to head', 'rivaliti', 'rivalry'])) {
      add(CardTemplate.rivalry, 4);
    }
    if (has(['calon', 'nominees', 'shortlist', 'pencalonan'])) {
      add(CardTemplate.awardNominee, 4);
    }
    if (has(['anugerah', 'award'])) add(CardTemplate.awardNominee, 2);

    // --- Fixtures ---
    if (has([
      'perlawanan seterusnya',
      'next match',
      'aksi seterusnya',
      'jadual seterusnya',
    ])) {
      add(CardTemplate.nextUp, 4);
    }
    if (has(['akan menentang', 'set to face', 'faces ']) ||
        (scorePattern && has(['kickoff', 'sepak mula', 'waktu perlawanan']))) {
      add(CardTemplate.matchPreview, 3);
    }
    if (has(['kick-off', 'kickoff', 'sepak mula']) &&
        has(['menentang', 'vs', 'versus'])) {
      add(CardTemplate.matchPreview, 3);
    }

    // --- Data / quotes / misc ---
    if (has(['expected goals', 'gol dijangka', 'xg'])) {
      add(CardTemplate.statsDashboard, 4);
    }
    if (has([
      'season review',
      'ulasan musim',
      'ringkasan musim',
      'recap musim',
    ])) {
      add(CardTemplate.seasonReview, 4);
    }
    if (has(['temu bual', 'interview', 'soal jawab']) &&
        '?'.allMatches(lower).length >= 2) {
      add(CardTemplate.profileQA, 4);
    }
    if (has(['statistik perlawanan', 'match stats', '3 statistik']) ||
        rx(RegExp(r'\btop\s*\d?\s*stat'))) {
      add(CardTemplate.topStats, 4);
    }
    if (has(['berkata', 'katanya', ' said', 'statement rasmi'])) {
      add(CardTemplate.headlineQuote, 3);
    }
    if (rx(RegExp(r'["“][^"”]{20,}["”]'))) {
      add(CardTemplate.headlineQuote, 2);
    }
    if (has(['hat-trick', 'hat trick'])) {
      add(CardTemplate.playerSpotlight, 3);
    }
    if (has(['breaking', 'terkini', 'eksklusif', 'just in'])) {
      add(CardTemplate.breakingNews, 2);
    }
    if (has(['prestasi', 'performance']) &&
        has(['rating', 'penilaian', 'dinilai'])) {
      add(CardTemplate.playerSpotlight, 3);
    }

    if (scores.isEmpty) return null;

    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = ranked.first;
    final second = ranked.length > 1 ? ranked[1].value : 0.0;
    final confidence = (0.45 + top.value * 0.07 + (top.value - second) * 0.05)
        .clamp(0.0, 0.95);

    return CardTemplateClassification(
      template: top.key,
      confidence: confidence,
      source: CardClassificationSource.heuristic,
    );
  }

  /// Parses an AI classifier reply: a JSON object with `template_intent`
  /// (or `template`) and optional `confidence`. Tolerates code fences and
  /// surrounding prose. Returns null when nothing usable is present.
  static CardTemplateClassification? parseAiResponse(
    String raw, {
    CardClassificationSource source = CardClassificationSource.ai,
  }) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start == -1 || end <= start) return null;
    final body = raw.substring(start, end + 1);

    String? intent;
    var confidence = 0.8;
    for (final match in RegExp(
      r'"(?:template_intent|template)"\s*:\s*"([^"]+)"',
    ).allMatches(body)) {
      intent = match.group(1);
    }
    final confMatch = RegExp(r'"confidence"\s*:\s*([0-9]+(?:\.[0-9]+)?)')
        .firstMatch(body);
    if (confMatch != null) {
      confidence = double.tryParse(confMatch.group(1)!) ?? confidence;
    }
    if (intent == null) return null;

    final template = CardTemplate.fromIntent(intent.trim());
    // fromIntent falls back to socialPost for unknown values; only accept
    // it when the model literally said so.
    if (template == CardTemplate.socialPost &&
        intent.trim() != CardTemplate.socialPost.templateIntent) {
      return null;
    }
    if (template == CardTemplate.freeform) return null;
    return CardTemplateClassification(
      template: template,
      confidence: confidence.clamp(0.0, 1.0),
      source: source,
    );
  }

  /// Text used for classification: headline + hook + micro-proof + the
  /// head of the body (signals concentrate early; capping also keeps any
  /// downstream AI classifier call tiny).
  static String _classifierText(CardBrief brief) {
    final body = brief.fullText ?? '';
    final head = body.length > 2000 ? body.substring(0, 2000) : body;
    return [
      brief.headline,
      brief.subtext,
      brief.microStat ?? '',
      head,
    ].join('\n');
  }
}
