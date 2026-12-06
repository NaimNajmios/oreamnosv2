import '../models/card_field.dart';
import '../models/card_field_registry.dart';
import '../models/card_template.dart';

/// Result from [CardDataNormalizer.normalize].
class NormalizedResult {
  const NormalizedResult({required this.json, required this.missingKeys});

  /// The cleaned and normalized JSON payload.
  final Map<String, dynamic> json;

  /// Set of registered required field keys that were missing or empty.
  final Set<String> missingKeys;
}

/// Post-parse normalizer that validates, cleans, and enforces constraints on raw LLM JSON.
class CardDataNormalizer {
  const CardDataNormalizer._();

  static const Set<String> _placeholderTokens = {
    'n/a',
    'na',
    '-',
    '—',
    '--',
    'null',
    'none',
    'tbd',
    'unknown',
    'tiada',
    'undefined',
    'n/d',
    'nil',
  };

  /// Normalizes [rawJson] against [template]'s field descriptors in [CardFieldRegistry].
  static NormalizedResult normalize(
    CardTemplate template,
    Map<String, dynamic> rawJson,
  ) {
    final fields = CardFieldRegistry.fieldsFor(template);
    final cleaned = Map<String, dynamic>.from(rawJson);
    final missing = <String>{};

    for (final field in fields) {
      // 1. Check aliases if primary key is missing or blank
      var val = cleaned[field.key];
      if (val == null || (val is String && val.trim().isEmpty)) {
        for (final alias in field.aliases) {
          final aliasVal = cleaned[alias];
          if (aliasVal != null &&
              (aliasVal is! String || aliasVal.trim().isNotEmpty)) {
            val = aliasVal;
            cleaned[field.key] = val;
            break;
          }
        }
      }

      // 2. Clean string fields and enforce maxChars
      if (val is String) {
        var s = val.trim();
        if (_placeholderTokens.contains(s.toLowerCase())) {
          s = '';
        }
        if (s.length > field.maxChars && field.maxChars > 0) {
          // Truncate cleanly: prefer a sentence boundary (≥55% of cap),
          // then a word boundary (≥60%), matching CardContentRefiner.
          final window = s.substring(0, field.maxChars);
          var sentenceEnd = -1;
          for (final marker in const ['. ', '! ', '? ']) {
            final idx = window.lastIndexOf(marker);
            if (idx > sentenceEnd) sentenceEnd = idx;
          }
          if (sentenceEnd >= field.maxChars * 0.55 && sentenceEnd > 0) {
            s = s.substring(0, sentenceEnd + 1).trim();
          } else {
            var cut = window;
            final lastSpace = cut.lastIndexOf(' ');
            if (lastSpace > field.maxChars * 0.6) {
              cut = cut.substring(0, lastSpace);
            }
            s = '$cut…';
          }
        }
        cleaned[field.key] = s;
        val = s;
      }

      // 3. Track missing required fields
      if (field.required) {
        final isBlank =
            isBlankValue(val) ||
            (val is num &&
                val == 0 &&
                field.type == CardFieldType.number &&
                field.key.contains('Score') == false);
        if (isBlank) {
          missing.add(field.key);
        }
      }
    }

    return NormalizedResult(json: cleaned, missingKeys: missing);
  }

  /// The single blank definition for card fields: null, empty/whitespace
  /// text, placeholder tokens ('N/A', '-', 'tbd', … via [cleanValue]), or
  /// an empty list. Numbers and bools are never blank by this definition.
  static bool isBlankValue(Object? value) {
    if (value == null) return true;
    if (value is String) return cleanValue(value).isEmpty;
    if (value is List) return value.isEmpty;
    return false;
  }

  /// Strips placeholder tokens from a single string value.
  static String cleanValue(String? raw) {
    if (raw == null) return '';
    final s = raw.trim();
    if (_placeholderTokens.contains(s.toLowerCase())) return '';
    return s;
  }
}
