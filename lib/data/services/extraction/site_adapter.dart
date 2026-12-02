import 'package:dio/dio.dart';
import 'package:oreamnos/domain/models/curated_post.dart';

/// A site-specific extractor that runs before the generic fallback ladder.
abstract class SiteAdapter {
  /// Higher priority adapters are consulted first.
  int get priority;

  bool canHandle(Uri uri);

  Future<ExtractedArticle?> extract(Uri uri, {CancelToken? cancelToken});
}
