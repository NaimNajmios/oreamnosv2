import 'dart:convert';

import 'package:html/dom.dart' show Document;
import 'package:html/parser.dart' show parse;
import 'package:oreamnos/domain/services/json_cleaner.dart';

import 'extraction_models.dart';

/// Reads JSON-LD article metadata. Many news sites expose the full body in
/// `NewsArticle.articleBody`, which avoids DOM scraping entirely.
class JsonLdExtractor {
  static const _articleTypes = {
    'article',
    'newsarticle',
    'analysisnewsarticle',
    'askpublicnewsarticle',
    'backgroundnewsarticle',
    'opinionnewsarticle',
    'reportagenewsarticle',
    'reviewnewsarticle',
    'blogposting',
    'liveblogposting',
    'techarticle',
    'webpage',
    'itempage',
  };

  static StructuredMetadata? extract(String html, {Document? document}) {
    document ??= parse(html);
    final candidates = <Map<String, dynamic>>[];

    for (final script in document.querySelectorAll(
      'script[type="application/ld+json"]',
    )) {
      final raw = script.text.trim();
      if (raw.isEmpty) continue;
      try {
        _flatten(jsonDecode(raw), candidates);
      } catch (_) {
        try {
          final repaired = JsonCleaner.decode(raw);
          _flatten(repaired, candidates);
        } catch (_) {
          // Malformed block — ignore it and try the next one.
        }
      }
    }

    // Prefer nodes that actually carry an article body.
    final withBody = candidates.where(
      (n) => _text(n['articleBody']).isNotEmpty,
    );
    final ordered = [
      ...withBody,
      ...candidates.where((n) => !withBody.contains(n)),
    ];

    for (final node in ordered) {
      if (!_isArticle(node)) continue;
      final body = _text(node['articleBody']);
      if (body.isEmpty) continue;
      final metadata = _fromNode(node);
      if (metadata.hasUsableBody) return metadata;
    }

    // No usable articleBody: still harvest the metadata from the first
    // article-like node so it can be merged into a later stage.
    for (final node in ordered) {
      if (!_isArticle(node)) continue;
      final metadata = _fromNode(node);
      if (metadata.title != null ||
          metadata.author != null ||
          metadata.publishedAt != null ||
          metadata.imageUrl != null) {
        return metadata;
      }
    }
    return null;
  }

  static void _flatten(Object? value, List<Map<String, dynamic>> out) {
    if (value is Map) {
      final node = value.map((k, v) => MapEntry(k.toString(), v));
      out.add(Map<String, dynamic>.from(node));
      final graph = node['@graph'];
      if (graph != null) _flatten(graph, out);
      for (final key in const ['mainEntity', 'item', 'hasPart']) {
        if (node.containsKey(key)) _flatten(node[key], out);
      }
    } else if (value is List) {
      for (final item in value) {
        _flatten(item, out);
      }
    }
  }

  static bool _isArticle(Map<String, dynamic> node) {
    final raw = node['@type'];
    final types = <String>[];
    if (raw is String) {
      types.add(raw.toLowerCase());
    } else if (raw is List) {
      for (final item in raw) {
        types.add(item.toString().toLowerCase());
      }
    }
    return types.any(_articleTypes.contains);
  }

  static StructuredMetadata _fromNode(Map<String, dynamic> node) {
    return StructuredMetadata(
      body: _text(node['articleBody']).isEmpty
          ? null
          : _text(node['articleBody']),
      title: _textOrNull(node['headline']) ?? _textOrNull(node['name']),
      description: _textOrNull(node['description']),
      publishedAt: DateTime.tryParse(_text(node['datePublished'])),
      author: _author(node['author']),
      imageUrl: _image(node['image']),
    );
  }

  static String _text(Object? value) => value?.toString().trim() ?? '';

  static String? _textOrNull(Object? value) {
    final text = _text(value);
    return text.isEmpty ? null : text;
  }

  static String? _author(Object? value) {
    if (value is String) return _textOrNull(value);
    if (value is Map) {
      return _textOrNull(value['name']) ?? _textOrNull(value['url']);
    }
    if (value is List) {
      for (final item in value) {
        final author = _author(item);
        if (author != null) return author;
      }
    }
    return null;
  }

  static String? _image(Object? value) {
    if (value is String) return _textOrNull(value);
    if (value is Map) return _textOrNull(value['url']);
    if (value is List) {
      for (final item in value) {
        final image = _image(item);
        if (image != null) return image;
      }
    }
    return null;
  }
}
