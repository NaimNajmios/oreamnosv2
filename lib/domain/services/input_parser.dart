/// Finds a link anywhere inside pasted/shared text and splits it from the
/// user's own words.
///
/// This replaces the old whole-string checks (`IntentClassifier` prefix
/// match, `WebScraperService.isUrl` space rejection) under which
/// `"read this https://…"` was treated as plain text and the link was never
/// fetched. Pure Dart: no Flutter, no I/O, unit-testable in isolation.
class ParsedInput {
  const ParsedInput({
    required this.text,
    required this.link,
    required this.originalInput,
    this.links = const [],
  });

  /// The input with all detected links removed (whitespace cleaned).
  /// Empty when the input was a pure link.
  final String text;

  /// The first valid link found, scheme-normalised. Null when none.
  final String? link;

  /// Every distinct valid link found, in order of appearance,
  /// scheme-normalised. Empty when none. [link] is `links.first` when
  /// non-empty — callers that only care about the primary link keep
  /// using [link]; multi-link composition uses this list.
  final List<String> links;

  final String originalInput;

  bool get hasLink => link != null;
  bool get isPureLink => link != null && text.isEmpty;
  bool get hasTextWithLink => link != null && text.isNotEmpty;

  /// Appends extracted linked content to the original text, verbatim and
  /// first — the generation-prompt shape for text+link inputs:
  /// `original + LINKED CONTENT (url) blocks`. Blocks are appended in
  /// order; empty blocks are skipped. Callers apply the character budget
  /// per block before calling (see `GenerationPromptManager`).
  static String appendLinkedContent(
    String originalText,
    List<({String url, String text})> blocks,
  ) {
    final buf = StringBuffer(originalText.trim());
    for (final block in blocks) {
      final text = block.text.trim();
      if (text.isEmpty) continue;
      buf
        ..writeln()
        ..writeln()
        ..writeln('---')
        ..writeln('LINKED CONTENT (${block.url}):')
        ..writeln(text);
    }
    return buf.toString().trim();
  }

  /// Two labelled sections for a generation/research prompt: the user's own
  /// text first (instruction/context), then the linked page's content as
  /// material. With no linked content this is just the user's text.
  static String composeTextWithLink({
    required String userText,
    String? linkedText,
    String? linkedUrl,
  }) {
    final user = userText.trim();
    final linked = (linkedText ?? '').trim();
    if (linked.isEmpty) return user;
    final buf = StringBuffer()
      ..writeln('USER TEXT:')
      ..writeln(user.isEmpty ? '(none)' : user)
      ..writeln('')
      ..writeln(
        linkedUrl == null ? 'LINKED ARTICLE:' : 'LINKED ARTICLE ($linkedUrl):',
      )
      ..writeln(linked);
    return buf.toString().trim();
  }
}

class InputParser {
  static final RegExp _urlRegex = RegExp(
    r'(https?:\/\/[^\s<>"]+|www\.[^\s<>"]+|(?:[a-zA-Z0-9-]+\.)+[a-zA-Z]{2,6}(?:\/[^\s<>"]*)?)',
    caseSensitive: false,
  );

  /// Hosts that only ever redirect to the real destination. Resolution
  /// happens before any site-specific extractor sees the URL.
  static const Set<String> shortLinkHosts = {
    't.co',
    'bit.ly',
    'tinyurl.com',
    'rb.gy',
    'cutt.ly',
    'is.gd',
    'shorturl.at',
    'rebrand.ly',
    'bl.ink',
  };

  static bool isShortLink(String url) {
    final host = Uri.tryParse(normalize(url))?.host.toLowerCase() ?? '';
    if (shortLinkHosts.contains(host)) return true;
    return host.startsWith('www.') &&
        shortLinkHosts.contains(host.substring(4));
  }

  /// Adds a scheme when missing (bare domain / `www.` forms).
  static String normalize(String url) {
    final t = url.trim();
    final lower = t.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) return t;
    return 'https://$t';
  }

  static String _cleanTrailingPunctuation(String url) {
    var u = url;
    while (u.isNotEmpty &&
        (u.endsWith('.') ||
            u.endsWith(',') ||
            u.endsWith(')') ||
            u.endsWith(']') ||
            u.endsWith('!') ||
            u.endsWith('?') ||
            u.endsWith(';') ||
            u.endsWith('"') ||
            u.endsWith("'"))) {
      u = u.substring(0, u.length - 1);
    }
    return u;
  }

  /// Returns true when [candidate] parses to a URL whose host contains a
  /// dot — the same validity bar `SharedContentParser` applies, so a bare
  /// word like `hello` never counts as a link.
  static bool _isValidLink(String candidate) {
    final uri = Uri.tryParse(normalize(candidate));
    return uri != null && uri.hasAuthority && uri.host.contains('.');
  }

  /// Parses [input], extracting every distinct valid link anywhere in it.
  /// When no link is found the result is the untouched (trimmed) text.
  static ParsedInput parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const ParsedInput(text: '', link: null, originalInput: '');
    }

    final links = <String>[];
    final spans = <(int, int)>[];
    for (final match in _urlRegex.allMatches(trimmed)) {
      final rawCandidate = match.group(0)!;
      final cleanCandidate = _cleanTrailingPunctuation(rawCandidate);
      if (!_isValidLink(cleanCandidate)) continue;

      final link = normalize(cleanCandidate);
      spans.add((match.start, match.end));
      if (!links.contains(link)) links.add(link);
    }

    if (links.isEmpty) {
      return ParsedInput(text: trimmed, link: null, originalInput: trimmed);
    }

    // Remove every matched span, then tidy per line so the sentences the
    // links sat in keep their meaning (and their trailing punctuation).
    final buf = StringBuffer();
    var cursor = 0;
    for (final (start, end) in spans) {
      buf.write(trimmed.substring(cursor, start));
      buf.write(' ');
      cursor = end;
    }
    buf.write(trimmed.substring(cursor));
    final text = buf
        .toString()
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .join('\n')
        .trim();

    return ParsedInput(
      text: text,
      link: links.first,
      links: links,
      originalInput: trimmed,
    );
  }

  /// First valid link anywhere in [input], or null. Convenience for
  /// callers that only need detection (intent classification, chips).
  static String? findLink(String input) => parse(input).link;

  /// Every distinct valid link anywhere in [input], in order.
  static List<String> findAllLinks(String input) => parse(input).links;
}
