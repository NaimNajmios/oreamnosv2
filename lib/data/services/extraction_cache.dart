import 'dart:collection';

import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/domain/models/curated_post.dart';

class _CacheEntry {
  final ExtractedArticle article;
  final DateTime storedAt;

  const _CacheEntry(this.article, this.storedAt);
}

/// Small in-memory LRU keyed by canonical URL. Shared by the scrape and
/// research steps so a page is not fetched twice for one generation.
class ExtractionCache {
  final LinkedHashMap<String, _CacheEntry> _entries =
      LinkedHashMap<String, _CacheEntry>();

  ExtractedArticle? get(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.storedAt) >
        AppConstants.extractionCacheTtl) {
      _entries.remove(key);
      return null;
    }
    // Refresh recency.
    _entries.remove(key);
    _entries[key] = entry;
    return entry.article;
  }

  void put(String key, ExtractedArticle article) {
    if (article.text.trim().isEmpty) return;
    _entries.remove(key);
    _entries[key] = _CacheEntry(article, DateTime.now());
    while (_entries.length > AppConstants.extractionCacheMaxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }

  void clear() => _entries.clear();
}
