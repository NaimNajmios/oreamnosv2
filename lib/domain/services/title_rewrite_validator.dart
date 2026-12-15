import 'package:oreamnos/domain/models/title_rewrite_style.dart';
import 'package:oreamnos/domain/services/json_cleaner.dart';

/// Parsed model output for a title rewrite. The prompt asks for a tiny JSON
/// object so the model can explicitly decline a style (`style_applied: false`)
/// instead of forcing an awkward clickbait/question hook. Plain-text replies
/// (older prompts, small models) are still accepted as an applied style and
/// validated the same way.
class ParsedTitleRewrite {
  const ParsedTitleRewrite({required this.title, required this.styleApplied});

  final String title;
  final bool styleApplied;
}

/// Pure, unit-testable cleaning + style validation for rewritten titles.
///
/// Validation runs in Dart (not only in the prompt) so an invalid or
/// ungrounded result can never overwrite the post title. `generate_view_model`
/// retries once with the failure reason, then falls back to a grounded title.
class TitleRewriteValidator {
  const TitleRewriteValidator._();

  static const List<String> _bannedClickbaitPhrases = [
    'anda tidak akan percaya',
    'anda tak akan percaya',
    'jangan terkejut',
    'apa yang berlaku seterusnya',
    'anda perlu tahu',
    'ini yang perlu anda tahu',
    'anda tidak akan sangka',
    'tak sangka',
  ];

  static final RegExp _questionWord = RegExp(
    r'\b(adakah|apakah|siapakah|bagaimanakah|bagaimana|mengapakah|mengapa|'
    r'kenapakah|kenapa|bilakah|bila|dimanakah|di mana|berapakah|berapa|'
    r'manakah|yang mana|siapa)\b',
    caseSensitive: false,
  );

  static final RegExp _readerAddress = RegExp(
    r'\b(anda|awak|kamu)\b',
    caseSensitive: false,
  );

  static final RegExp _labelPrefix = RegExp(
    r'^(title|tajuk|soalan|question)\s*:\s*',
    caseSensitive: false,
  );

  static final RegExp _edgeNoise = RegExp(r'^["“”#\-\*\s]+|["“”\*\s]+$');

  static final RegExp _numberToken = RegExp(r'\d+(?:[.\-–:]\d+)?%?');

  static final RegExp _entityCandidate = RegExp(r"[A-Z][A-Za-z0-9'’\-]+");

  static final RegExp _wordToken = RegExp(r"[A-Za-zÀ-ÿ0-9'’\-]+");

  static const Set<String> _stopwords = {
    'yang',
    'dan',
    'di',
    'ke',
    'dari',
    'daripada',
    'pada',
    'dalam',
    'untuk',
    'dengan',
    'atau',
    'ini',
    'itu',
    'ialah',
    'adalah',
    'akan',
    'telah',
    'sudah',
    'tidak',
    'tak',
    'bukan',
    'oleh',
    'sebagai',
    'selepas',
    'sebelum',
    'kepada',
    'bagi',
    'lebih',
    'paling',
    'juga',
    'hanya',
    'masih',
    'the',
    'a',
    'an',
    'in',
    'on',
    'at',
    'after',
    'before',
    'according',
    'however',
    'but',
    'his',
    'her',
    'their',
    'this',
    'that',
    'these',
    'those',
    'it',
    'we',
    'they',
    'he',
    'she',
    'if',
    'when',
    'while',
    'despite',
    'with',
    'for',
    'from',
    'and',
    'or',
    'as',
    'by',
    'to',
    'of',
    'is',
    'are',
    'was',
    'were',
    'be',
    'been',
    'has',
    'have',
    'had',
    'will',
    'would',
    'can',
    'could',
    'should',
    'saturday',
    'sunday',
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
  };

  /// Extracts `title` + `style_applied` from a model reply. Never throws.
  static ParsedTitleRewrite parse(String raw) {
    var titleText = raw.trim();
    var styleApplied = true;
    try {
      if (titleText.contains('{')) {
        final decoded = JsonCleaner.decode(titleText);
        final title = decoded['title'];
        if (title is String) {
          titleText = title;
          final applied = decoded['style_applied'] ?? decoded['styleApplied'];
          if (applied is bool) {
            styleApplied = applied;
          } else if (applied is String) {
            styleApplied = applied.toLowerCase() != 'false';
          }
        }
      }
    } catch (_) {
      // Plain-text reply — keep the whole text as the candidate title.
    }
    return ParsedTitleRewrite(
      title: cleanTitle(titleText),
      styleApplied: styleApplied,
    );
  }

  /// Tidies a model-returned title: strips "Title:" labels, markdown noise,
  /// surrounding quotes, collapses whitespace to one line and caps at 100
  /// chars on a word boundary.
  static String cleanTitle(String raw) {
    var cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    cleaned = cleaned.replaceFirst(_labelPrefix, '');
    cleaned = cleaned.replaceAll(_edgeNoise, '').trim();
    cleaned = cleaned.replaceFirst(_labelPrefix, '');
    cleaned = cleaned.replaceAll(_edgeNoise, '').trim();
    if (cleaned.length > 100) {
      final cut = cleaned.substring(0, 100);
      final lastSpace = cut.lastIndexOf(' ');
      cleaned = (lastSpace > 40 ? cut.substring(0, lastSpace) : cut).trim();
    }
    return cleaned;
  }

  /// Returns `null` when [title] is valid for [style] and grounded in [body],
  /// otherwise an English reason the model can act on in its correction retry.
  static String? validate({
    required TitleRewriteStyle style,
    required String title,
    required String body,
  }) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return 'the title was empty';

    final numberProblem = _validateNumbers(trimmed, body);
    if (numberProblem != null) return numberProblem;

    switch (style) {
      case TitleRewriteStyle.clickbait:
        return _validateClickbait(trimmed, body);
      case TitleRewriteStyle.question:
        return _validateQuestion(trimmed, body);
      case TitleRewriteStyle.faithful:
      case TitleRewriteStyle.engaging:
        return null;
    }
  }

  static String? _validateNumbers(String title, String body) {
    final bodyLower = body.toLowerCase();
    for (final match in _numberToken.allMatches(title)) {
      final token = match.group(0)!;
      if (!bodyLower.contains(token.toLowerCase())) {
        return 'the title mentions "$token", which is not in the post content';
      }
    }
    return null;
  }

  static String? _validateClickbait(String title, String body) {
    final lower = title.toLowerCase();
    for (final phrase in _bannedClickbaitPhrases) {
      if (lower.contains(phrase)) {
        return 'a Clickbait title must not use the generic teaser phrase '
            '"$phrase" — name the subject and a real detail instead';
      }
    }
    if (!_hasBodyGrounding(title, body)) {
      return 'a Clickbait title must name the team, player, score or concrete '
          'event from the post content';
    }
    return null;
  }

  static String? _validateQuestion(String title, String body) {
    if (!title.endsWith('?')) {
      return 'a Question hook must end with a question mark';
    }
    final questionMarks = '?'.allMatches(title).length;
    if (questionMarks != 1) {
      return 'a Question hook must be a single question with one question mark';
    }
    if (!_questionWord.hasMatch(title)) {
      return 'a Question hook must use an interrogative word such as '
          'Adakah, Apakah, Siapakah, Bagaimana, Mengapa or Berapa';
    }
    if (_readerAddress.hasMatch(title)) {
      return 'a Question hook must not address the reader with "anda" — ask '
          'about the subject/event instead';
    }
    if (!_hasBodyGrounding(title, body)) {
      return 'a Question hook must name the team, player, score or concrete '
          'event from the post content';
    }
    return null;
  }

  static bool _hasBodyGrounding(String title, String body) {
    final entities = _bodyEntities(body);
    if (entities.isEmpty) return true;
    final titleLower = title.toLowerCase();
    return entities.any((e) => titleLower.contains(e.toLowerCase()));
  }

  static Set<String> _bodyEntities(String body) {
    final entities = <String>{};
    for (final match in _entityCandidate.allMatches(body)) {
      final value = match.group(0)!;
      if (value.length < 2) continue;
      if (_stopwords.contains(value.toLowerCase())) continue;
      entities.add(value);
    }
    if (entities.isNotEmpty) return entities;
    // Body with no capitalised names/numbers: fall back to content words so a
    // purely lower-case post can still be grounded.
    for (final match in _wordToken.allMatches(body)) {
      final value = match.group(0)!;
      if (value.length < 5) continue;
      if (RegExp(r'^\d').hasMatch(value)) continue;
      if (_stopwords.contains(value.toLowerCase())) continue;
      entities.add(value);
    }
    return entities;
  }
}
