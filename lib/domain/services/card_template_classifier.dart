import '../models/card_template.dart';

/// How a classification was produced.
enum CardClassificationSource { ai, fallback }

/// Result of template classification for one brief.
class CardTemplateClassification {
  final CardTemplate template;

  /// 0–1 confidence reported by the classifying model, clamped to range.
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

/// Parses AI template-classification replies.
///
/// Classification itself is done by the configured AI provider (by default
/// the provider/model that generated the post); this helper only turns the
/// model's JSON reply into a typed result.
abstract final class CardTemplateClassifier {
  /// AI classifications below this are treated as weak evidence and only
  /// used when nothing better exists.
  static const double aiAcceptThreshold = 0.50;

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
}
