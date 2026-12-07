import 'package:oreamnos/domain/services/input_parser.dart';

import 'url_detector.dart';

class ParsedSharedContent {
  final String? primaryUrl;
  final UrlType urlType;
  final String accompanyingText;
  final bool isPureUrl;
  final String originalInput;

  /// Every distinct detected link (sanitised), in order of appearance.
  /// [primaryUrl] is the first entry when non-empty.
  final List<String> allUrls;

  const ParsedSharedContent({
    this.primaryUrl,
    required this.urlType,
    this.accompanyingText = '',
    this.isPureUrl = false,
    required this.originalInput,
    this.allUrls = const [],
  });

  /// Recommended display text for input controllers.
  /// If it's a pure URL, displays the clean URL. If there is commentary + URL,
  /// returns the sanitized input.
  String get displayInput {
    if (isPureUrl && primaryUrl != null) {
      return primaryUrl!;
    }
    if (primaryUrl != null && accompanyingText.isNotEmpty) {
      return '$accompanyingText\n$primaryUrl'.trim();
    }
    return originalInput.trim();
  }
}

class SharedContentParser {
  static const Set<String> _trackingParams = {
    'utm_source',
    'utm_medium',
    'utm_campaign',
    'utm_term',
    'utm_content',
    's',
    't',
    'ref_src',
    'ref_url',
    'fbclid',
    'gclid',
    'igshid',
    'si',
  };

  /// Parses raw shared or pasted text to detect and extract URLs, strip
  /// tracking parameters, and capture accompanying text.
  ///
  /// Link *detection* is delegated to the canonical `InputParser`
  /// (domain layer) so the screen chip, intent classifier, enrich
  /// use-case and this parser all split text/link identically; this
  /// wrapper only adds tracking-param sanitisation and URL typing.
  static ParsedSharedContent parse(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const ParsedSharedContent(
        urlType: UrlType.notUrl,
        originalInput: '',
      );
    }

    final parsedInput = InputParser.parse(trimmed);
    if (parsedInput.link == null) {
      return ParsedSharedContent(
        urlType: UrlType.notUrl,
        accompanyingText: trimmed,
        originalInput: trimmed,
      );
    }

    // Strip tracking parameters, de-duplicating after sanitisation.
    final cleanUrls = <String>[];
    for (final link in parsedInput.links) {
      final clean = sanitizeUrl(link);
      if (!cleanUrls.contains(clean)) cleanUrls.add(clean);
    }
    final cleanUrl = cleanUrls.first;

    return ParsedSharedContent(
      primaryUrl: cleanUrl,
      urlType: UrlDetector.classifyUrl(cleanUrl),
      accompanyingText: parsedInput.text,
      isPureUrl: parsedInput.isPureLink,
      originalInput: trimmed,
      allUrls: cleanUrls,
    );
  }

  /// Removes tracking parameters (utm_*, s, t, etc.) from a URL while preserving
  /// functional parameters.
  static String sanitizeUrl(String rawUrl) {
    var urlToParse = _cleanTrailingPunctuation(rawUrl.trim());
    final hasScheme =
        urlToParse.toLowerCase().startsWith('http://') ||
        urlToParse.toLowerCase().startsWith('https://');
    if (!hasScheme) {
      urlToParse = 'https://$urlToParse';
    }

    final uri = Uri.tryParse(urlToParse);
    if (uri == null) return rawUrl;

    final filteredParams = Map<String, String>.from(uri.queryParameters);
    filteredParams.removeWhere(
      (key, _) => _trackingParams.contains(key.toLowerCase()),
    );

    final cleanUri = filteredParams.isEmpty
        ? uri.replace(query: '')
        : uri.replace(queryParameters: filteredParams);

    var result = cleanUri.toString();
    if (result.endsWith('?')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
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
}
