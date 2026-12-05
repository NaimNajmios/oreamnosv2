import 'package:html/dom.dart';
import 'package:html/parser.dart' show parse;
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:reader_mode/reader_mode.dart' as readability;

import 'extraction_models.dart';
import 'html_fetcher.dart';
import 'json_ld_extractor.dart';
import 'meta_extractor.dart';
import 'quality_scorer.dart';

/// Runs the three local strategies against one fetched page in priority
/// order: JSON-LD `articleBody`, Readability, then a corrected DOM fallback.
class DirectExtractor {
  const DirectExtractor();

  ExtractionOutcome? extract(FetchedPage page, {required String requestedUrl}) {
    final Document document;
    try {
      document = parse(page.html);
    } catch (_) {
      return null;
    }

    // One parse for the DOM walk, meta and JSON-LD stages. Readability still
    // needs the raw string because it does its own cleaning.
    final meta = MetaExtractor.extract(page.html, document: document);
    final jsonLd = JsonLdExtractor.extract(page.html, document: document);
    final canonical = meta.canonicalUrl ?? requestedUrl;
    final domain = Uri.tryParse(requestedUrl)?.host ?? '';
    final favicon = _resolveFavicon(document, requestedUrl, domain);
    final siteName = _resolveSiteName(meta, domain);
    final baseMetadata = StructuredMetadata(
      title: meta.title,
      description: meta.description,
      publishedAt: meta.publishedAt,
      author: meta.author,
      imageUrl: meta.imageUrl,
      canonicalUrl: canonical,
      language: meta.language,
      siteName: siteName,
    );
    final linkDensity = _linkDensity(document);

    final candidates = <ExtractionOutcome>[];
    final jsonLdMetadata = _merge(baseMetadata, jsonLd, null);

    if (jsonLd?.hasUsableBody == true) {
      candidates.add(
        _build(
          body: jsonLd!.body!,
          method: 'jsonld',
          metadata: jsonLdMetadata,
          url: requestedUrl,
          domain: domain,
          faviconUrl: favicon,
          title: jsonLdMetadata.title,
          linkDensity: linkDensity,
        ),
      );
    }

    // Readability receives the *unstripped* HTML: it performs its own
    // cleaning and needs the headline/byline from <header> elements.
    try {
      final article = readability.parse(
        page.html,
        parser: readability.ParserType.html,
        baseUri: canonical,
        charThreshold: 500,
      );
      if (article != null && article.textContent.trim().isNotEmpty) {
        candidates.add(
          _build(
            body: article.textContent,
            method: 'readability',
            metadata: _merge(baseMetadata, jsonLd, article),
            url: requestedUrl,
            domain: domain,
            faviconUrl: favicon,
            title: article.title.isNotEmpty
                ? article.title
                : baseMetadata.title,
            linkDensity: linkDensity,
          ),
        );
      }
    } catch (_) {
      // A malformed page must not abort the remaining local strategies.
    }

    final domBody = _domText(document);
    if (domBody.trim().isNotEmpty) {
      candidates.add(
        _build(
          body: domBody,
          method: 'dom',
          metadata: jsonLdMetadata,
          url: requestedUrl,
          domain: domain,
          faviconUrl: favicon,
          title: jsonLdMetadata.title,
          linkDensity: linkDensity,
        ),
      );
    }

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => b.quality.compareTo(a.quality));
    return candidates.first;
  }

  static ExtractionOutcome _build({
    required String body,
    required String method,
    required StructuredMetadata metadata,
    required String url,
    required String domain,
    required String? faviconUrl,
    required String? title,
    required double linkDensity,
  }) {
    final clean = WebScraperService.cleanTextPreserveParagraphs(body);
    final quality = QualityScorer.score(
      clean,
      title: title,
      linkDensity: linkDensity,
    );
    final article = ExtractedArticle(
      text: clean,
      url: url,
      domain: domain,
      pageTitle: metadata.title,
      description: metadata.description,
      faviconUrl: faviconUrl,
      siteName: metadata.siteName,
      method: method,
      quality: quality,
      publishedAt: metadata.publishedAt,
      author: metadata.author,
      imageUrl: metadata.imageUrl,
      canonicalUrl: metadata.canonicalUrl ?? url,
      language: metadata.language,
    );
    return ExtractionOutcome(
      article: article,
      method: method,
      quality: quality,
    );
  }

  static StructuredMetadata _merge(
    StructuredMetadata base,
    StructuredMetadata? jsonLd,
    readability.Article? article,
  ) {
    var result = base;
    if (article != null) {
      result = StructuredMetadata(
        title: result.title ?? (article.title.isEmpty ? null : article.title),
        description: result.description ?? article.excerpt,
        publishedAt:
            result.publishedAt ??
            DateTime.tryParse(article.publishedTime ?? ''),
        author: result.author ?? article.byline,
        imageUrl: result.imageUrl,
        canonicalUrl: result.canonicalUrl,
        language: result.language ?? article.lang,
        siteName: result.siteName ?? article.siteName,
      );
    }
    return jsonLd == null ? result : jsonLd.merge(result);
  }

  /// Removes nav/ads/comments/related boilerplate. Unlike the old
  /// implementation, `form` is never removed and `header` is kept inside an
  /// `<article>` (where news sites put the headline, byline and lede).
  static void stripUnwanted(Document document) {
    const selectors = [
      'script',
      'style',
      '.ad',
      '.ads',
      '.advertisement',
      '.social-share',
      '.share-buttons',
      '.comments',
      '.comment-section',
      '.related-posts',
      '.related',
      '.sidebar',
      '.newsletter',
      '.popup',
      '.modal',
    ];
    for (final selector in selectors) {
      for (final element in document.querySelectorAll(selector)) {
        element.remove();
      }
    }
    for (final selector in const ['nav', 'header', 'footer', 'aside']) {
      for (final element in document.querySelectorAll(selector)) {
        if (selector == 'header' && _insideArticle(element)) continue;
        element.remove();
      }
    }
  }

  static bool _insideArticle(Node node) {
    var parent = node.parent;
    while (parent != null) {
      if (parent.localName == 'article') return true;
      parent = parent.parent;
    }
    return false;
  }

  static String _domText(Document document) {
    stripUnwanted(document);
    final articles = document.getElementsByTagName('article');
    if (articles.isNotEmpty) {
      for (final article in articles) {
        final text = WebScraperService.cleanTextPreserveParagraphs(
          article.text,
        );
        if (text.length >= 200) return text;
      }
    }
    final paragraphs = document.getElementsByTagName('p');
    if (paragraphs.isNotEmpty) {
      final buffer = StringBuffer();
      for (final p in paragraphs) {
        final text = p.text.trim();
        if (text.isEmpty) continue;
        if (buffer.isNotEmpty) buffer.writeln('\n');
        buffer.writeln(text);
      }
      return WebScraperService.cleanTextPreserveParagraphs(buffer.toString());
    }
    return WebScraperService.cleanTextPreserveParagraphs(
      document.body?.text ?? '',
    );
  }

  static double _linkDensity(Document document) {
    final body = document.body;
    if (body == null) return 0;
    final total = body.text.length;
    if (total == 0) return 0;
    final links = document
        .querySelectorAll('a')
        .fold<int>(0, (sum, element) => sum + element.text.length);
    return (links / total).clamp(0.0, 1.0);
  }

  static String? _resolveFavicon(
    Document document,
    String baseUrl,
    String domain,
  ) {
    var href =
        document.querySelector('link[rel="icon"]')?.attributes['href'] ??
        document.querySelector('link[rel~="icon"]')?.attributes['href'] ??
        document
            .querySelector('link[rel="apple-touch-icon"]')
            ?.attributes['href'];
    if (href == null || href.trim().isEmpty) {
      if (domain.isEmpty) return null;
      return 'https://www.google.com/s2/favicons?domain=$domain&sz=32';
    }
    href = href.trim();
    if (href.startsWith('http')) return href;
    try {
      return Uri.parse(baseUrl).resolve(href).toString();
    } catch (_) {
      return href;
    }
  }

  static String? _resolveSiteName(StructuredMetadata meta, String domain) {
    final candidate = meta.siteName;
    if (candidate != null && candidate.isNotEmpty) {
      return candidate.length > 60
          ? candidate.substring(0, 60).trim()
          : candidate;
    }
    final title = meta.title;
    if (title != null && title.isNotEmpty) {
      for (final sep in [' | ', ' – ', ' — ', ' - ', ' :: ']) {
        if (!title.contains(sep)) continue;
        final last = title.split(sep).last.trim();
        if (last.isNotEmpty &&
            last.length <= 40 &&
            !last.contains('.') &&
            last != domain) {
          return last;
        }
      }
    }
    return null;
  }
}
