import '../models/card_data.dart';
import '../models/card_field.dart';
import '../models/card_field_registry.dart';
import '../models/card_template.dart';

/// Deterministic fit-to-card cleanup applied after extraction.
///
/// Generated posts are long-form: card fields must not carry markdown,
/// hashtags (caption furniture), URLs, or over-long prose. This refiner
/// cleans every string field by template role, then fits text fields to
/// their registry character caps at a sentence boundary where possible
/// (falling back to a word boundary) instead of the normalizer's purely
/// mechanical cut. Free of charge and reversible nothing — edits remain
/// undoable in the studio because refinement happens before the result
/// is committed to state.
abstract final class CardContentRefiner {
  static CardData refine(CardData data, CardTemplate template) {
    try {
      final json = Map<String, dynamic>.from(data.toJson());
      final fields = CardFieldRegistry.fieldsFor(template);
      final byKey = {for (final f in fields) f.key: f};

      for (final entry in json.entries.toList()) {
        final descriptor = byKey[entry.key];
        final value = entry.value;
        if (value is String) {
          final preserveNewlines = descriptor?.type == CardFieldType.quote;
          final cleaned = cleanText(value, preserveNewlines: preserveNewlines);
          json[entry.key] = (descriptor != null && descriptor.maxChars > 0)
              ? fitToCap(cleaned, descriptor.maxChars)
              : cleaned;
        } else if (value is List) {
          json[entry.key] = _refineList(value);
        }
      }
      return CardData.fromJson(json);
    } catch (_) {
      return data;
    }
  }

  static List<dynamic> _refineList(List<dynamic> items) {
    return items.map((item) {
      if (item is Map) {
        return item.map((key, value) {
          if (value is String) {
            return MapEntry(key, fitToCap(cleanText(value), 60));
          }
          return MapEntry(key, value);
        });
      }
      if (item is String) return fitToCap(cleanText(item), 60);
      return item;
    }).toList();
  }

  /// Strips markdown/URL/hashtag furniture and collapses whitespace.
  static String cleanText(String raw, {bool preserveNewlines = false}) {
    var text = raw;
    // Markdown images/links keep their human-readable label.
    text = text.replaceAllMapped(
      RegExp(r'!?\[([^\]]*)\]\([^)]*\)'),
      (m) => m.group(1) ?? '',
    );
    // Bare URLs never belong on a card.
    text = text.replaceAll(RegExp(r'https?://\S+'), '');
    // Heading markers before hashtag stripping (##### Title -> Title).
    text = text.replaceAll(RegExp(r'^\s{0,3}#{1,6}\s+', multiLine: true), '');
    // Hashtag tokens (caption furniture from the generated post).
    text = text.replaceAll(RegExp(r'\s+#[\p{L}\p{N}_]+', unicode: true), '');
    // Emphasis/code/strikethrough markers, keeping the inner text.
    text = text.replaceAll(RegExp(r'(\*\*|__|\*|_|`|~~)'), '');
    // Blockquote markers.
    text = text.replaceAll(RegExp(r'^\s*>\s?', multiLine: true), '');

    if (preserveNewlines) {
      text = text
          .split('\n')
          .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
          .join('\n')
          .replaceAll(RegExp(r'\n{3,}'), '\n\n')
          .trim();
    } else {
      text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    return text;
  }

  /// Fits [text] to [maxChars], preferring a sentence boundary at ≥55% of
  /// the cap, then a word boundary at ≥60%, then a hard cut. Appends an
  /// ellipsis only when a hard mid-word cut was unavoidable.
  static String fitToCap(String text, int maxChars) {
    if (maxChars <= 0 || text.length <= maxChars) return text;
    final window = text.substring(0, maxChars);

    var sentenceEnd = -1;
    for (final marker in const ['. ', '! ', '? ', '.\n', '… ']) {
      final idx = window.lastIndexOf(marker);
      if (idx > sentenceEnd) sentenceEnd = idx;
    }
    if (sentenceEnd >= (maxChars * 0.55).toInt() && sentenceEnd > 0) {
      return text.substring(0, sentenceEnd + 1).trim();
    }

    final lastSpace = window.lastIndexOf(' ');
    if (lastSpace >= (maxChars * 0.6).toInt() && lastSpace > 0) {
      return '${window.substring(0, lastSpace).trim()}…';
    }
    return '${window.trim()}…';
  }
}
