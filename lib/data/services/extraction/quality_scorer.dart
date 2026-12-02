import 'package:oreamnos/config/constants.dart';

/// Heuristic quality gate. Replaces the old `length < 100` check, which let
/// Cloudflare challenges, cookie walls and soft 404s through to the LLM.
class QualityScorer {
  /// Strong interstitial phrases. These are deliberately specific so a real
  /// article *about* JavaScript or cookies is not rejected.
  static final List<RegExp> blockPhrases = [
    RegExp(r'just a moment', caseSensitive: false),
    RegExp(r'verify you are human', caseSensitive: false),
    RegExp(r'checking your browser', caseSensitive: false),
    RegExp(r'enable javascript and cookies to continue', caseSensitive: false),
    RegExp(r'please enable javascript', caseSensitive: false),
    RegExp(r'access denied', caseSensitive: false),
    RegExp(r'cf-browser-verification', caseSensitive: false),
    RegExp(r'attention required!\s*\|\s*cloudflare', caseSensitive: false),
    RegExp(r'robot check', caseSensitive: false),
    RegExp(r'your request has been blocked', caseSensitive: false),
  ];

  static bool isInterstitial(String text) {
    final head = text.length > 4000 ? text.substring(0, 4000) : text;
    return blockPhrases.any((pattern) => pattern.hasMatch(head));
  }

  /// Returns a score in 0..1. [linkDensity] is the fraction of body text
  /// inside anchor tags (0..1).
  static double score(String text, {String? title, double linkDensity = 0}) {
    final body = text.trim();
    if (body.isEmpty) return 0;
    if (isInterstitial(body)) return 0.05;
    if (body.length < AppConstants.minExtractionChars) return 0.1;

    final words = body.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final paragraphs = body
        .split(RegExp(r'\n\s*\n'))
        .where((p) => p.trim().length > 40)
        .length;

    var score = 0.0;
    score += (body.length / 1500).clamp(0.0, 1.0) * 0.35;
    score += (paragraphs / 4).clamp(0.0, 1.0) * 0.25;
    score += (words / 250).clamp(0.0, 1.0) * 0.20;
    score -= (linkDensity.clamp(0.0, 1.0) * 0.6).clamp(0.0, 0.35);

    if (title != null && title.trim().isNotEmpty) {
      final titleWords = _significantWords(title);
      if (titleWords.isNotEmpty) {
        final textWords = _significantWords(body);
        final overlap =
            titleWords.intersection(textWords).length / titleWords.length;
        score += overlap * 0.20;
      }
    }

    return score.clamp(0.0, 1.0);
  }

  static Set<String> _significantWords(String text) => text
      .toLowerCase()
      .split(RegExp(r'\W+'))
      .where((word) => word.length > 3)
      .toSet();
}
