import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/models/extraction_failure.dart';

export 'package:oreamnos/domain/models/extraction_failure.dart';

class ExtractionException implements Exception {
  final ExtractionFailure failure;
  final String message;

  const ExtractionException(this.failure, [this.message = '']);

  @override
  String toString() => 'ExtractionException(${failure.name}): $message';
}

/// Per-call knobs for the fallback ladder. Remote fallbacks are opt-in
/// because they send the user's URL off-device.
class ExtractionLadderOptions {
  final bool allowTavily;
  final bool allowWayback;
  final bool allowMobileAmp;

  const ExtractionLadderOptions({
    this.allowTavily = true,
    this.allowWayback = false,
    this.allowMobileAmp = true,
  });
}

/// Metadata harvested from JSON-LD or Open Graph / `article:*` meta tags.
class StructuredMetadata {
  final String? body;
  final String? title;
  final String? description;
  final DateTime? publishedAt;
  final String? author;
  final String? imageUrl;
  final String? canonicalUrl;
  final String? language;
  final String? siteName;

  const StructuredMetadata({
    this.body,
    this.title,
    this.description,
    this.publishedAt,
    this.author,
    this.imageUrl,
    this.canonicalUrl,
    this.language,
    this.siteName,
  });

  /// JSON-LD `articleBody` is only worth short-circuiting the ladder when it
  /// is a real article body rather than a teaser.
  bool get hasUsableBody => body != null && body!.trim().length >= 500;

  /// First non-null value wins. Used so metadata from a failed extraction is
  /// never discarded by a later stage.
  StructuredMetadata merge(StructuredMetadata other) => StructuredMetadata(
    body: body ?? other.body,
    title: title ?? other.title,
    description: description ?? other.description,
    publishedAt: publishedAt ?? other.publishedAt,
    author: author ?? other.author,
    imageUrl: imageUrl ?? other.imageUrl,
    canonicalUrl: canonicalUrl ?? other.canonicalUrl,
    language: language ?? other.language,
    siteName: siteName ?? other.siteName,
  );
}

/// Internal stage result. The public boundary stays [ExtractedArticle] so
/// existing callers do not need to change during migration.
class ExtractionOutcome {
  final ExtractedArticle article;
  final String method;
  final double quality;

  const ExtractionOutcome({
    required this.article,
    required this.method,
    required this.quality,
  });

  bool get isUsable =>
      quality >= AppConstants.minExtractionQuality &&
      article.failure == null &&
      article.text.trim().isNotEmpty;
}
