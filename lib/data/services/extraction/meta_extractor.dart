import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;

import 'extraction_models.dart';

/// Reads Open Graph / `article:*` meta tags, canonical URL and document
/// language. These are always merged into the final result even when another
/// stage wins the body extraction.
class MetaExtractor {
  static StructuredMetadata extract(String html) {
    final Document document;
    try {
      document = parse(html);
    } catch (_) {
      return const StructuredMetadata();
    }

    return StructuredMetadata(
      title:
          _content(document, 'meta[property="og:title"]') ?? _title(document),
      description:
          _content(document, 'meta[name="description"]') ??
          _content(document, 'meta[property="og:description"]'),
      publishedAt:
          DateTime.tryParse(
            _content(document, 'meta[property="article:published_time"]') ?? '',
          ) ??
          DateTime.tryParse(_content(document, 'meta[name="date"]') ?? ''),
      author:
          _content(document, 'meta[name="author"]') ??
          _content(document, 'meta[property="article:author"]'),
      imageUrl: _content(document, 'meta[property="og:image"]'),
      canonicalUrl: _attribute(document, 'link[rel="canonical"]', 'href'),
      language:
          document.querySelector('html')?.attributes['lang'] ??
          _content(document, 'meta[http-equiv="content-language"]'),
      siteName: _content(document, 'meta[property="og:site_name"]'),
    );
  }

  static String? _content(Document document, String selector) {
    final value = _attribute(document, selector, 'content');
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String? _attribute(Document document, String selector, String name) {
    final value = document.querySelector(selector)?.attributes[name]?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  static String? _title(Document document) {
    final value = document.querySelector('title')?.text.trim();
    return value == null || value.isEmpty ? null : value;
  }
}
