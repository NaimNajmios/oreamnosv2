import '../../core/utils/version_compare.dart';

/// One downloadable APK asset from a GitHub release.
class ApkAsset {
  const ApkAsset({required this.url, this.sizeBytes, this.sha256});

  final String url;
  final int? sizeBytes;
  final String? sha256;
}

/// A GitHub release, reduced to the fields the app actually shows.
///
/// Parsing is intentionally tolerant: the API is third-party input and a
/// malformed asset list must not crash the update check.
class AppRelease {
  const AppRelease({
    required this.tag,
    required this.version,
    required this.name,
    required this.body,
    required this.htmlUrl,
    required this.publishedAt,
    required this.isPrerelease,
    this.apkUrl,
    this.apkSizeBytes,
    this.apkSha256,
    this.apkAssetsByAbi = const {},
  });

  /// Raw tag as published, e.g. `v1.2.0`.
  final String tag;

  /// Normalized version without the `v` prefix, e.g. `1.2.0`.
  final String version;

  final String name;

  /// Release notes in markdown, empty when the release has none.
  final String body;

  /// Human-facing release page.
  final String htmlUrl;

  final DateTime publishedAt;
  final bool isPrerelease;

  /// Direct download for the universal APK, when one is attached.
  final String? apkUrl;
  final int? apkSizeBytes;

  /// SHA-256 hex digest of the APK (`sha256:` prefix stripped), when GitHub
  /// reports it. Used to verify a downloaded update before installing.
  final String? apkSha256;

  /// Split-per-ABI uploads, keyed by ABI (`universal` for a universal APK).
  final Map<String, ApkAsset> apkAssetsByAbi;

  /// Picks the ABI-specific asset when one was published, otherwise falls
  /// back to the universal APK so older releases keep working.
  ApkAsset? apkForAbi(String abi) =>
      apkAssetsByAbi[abi] ?? apkAssetsByAbi['universal'];

  bool get hasApk => apkUrl != null && apkUrl!.isNotEmpty;

  factory AppRelease.fromJson(Map<String, dynamic> json) {
    final tag = (json['tag_name'] as String? ?? '').trim();
    final version = stripVersionPrefix(tag);
    final assets = json['assets'];

    String? apkUrl;
    int? apkSize;
    String? apkSha256;
    final byAbi = <String, ApkAsset>{};
    if (assets is List) {
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = (asset['name'] as String? ?? '').toLowerCase();
        if (!name.endsWith('.apk')) continue;
        final url = asset['browser_download_url'] as String?;
        if (url == null || url.isEmpty) continue;
        final size = asset['size'];
        final sizeBytes = size is num ? size.toInt() : null;
        final digest = asset['digest'];
        String? sha;
        if (digest is String && digest.isNotEmpty) {
          sha = digest.toLowerCase().startsWith('sha256:')
              ? digest.substring('sha256:'.length).toLowerCase()
              : digest.toLowerCase();
        }
        var abi = 'universal';
        for (final candidate in const [
          'arm64-v8a',
          'armeabi-v7a',
          'x86_64',
          'x86',
        ]) {
          if (name.contains(candidate)) {
            abi = candidate;
            break;
          }
        }
        byAbi.putIfAbsent(
          abi,
          () => ApkAsset(url: url, sizeBytes: sizeBytes, sha256: sha),
        );
        // Preserve the historical "first APK" contract for existing callers.
        if (apkUrl == null) {
          apkUrl = url;
          apkSize = sizeBytes;
          apkSha256 = sha;
        }
      }
    }

    return AppRelease(
      tag: tag,
      version: version,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : (tag.isNotEmpty ? tag : version),
      body: json['body'] as String? ?? '',
      htmlUrl: json['html_url'] as String? ?? '',
      publishedAt:
          DateTime.tryParse(json['published_at'] as String? ?? '')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      // Trust the flag, but a hyphenated tag is a pre-release by our own
      // convention even if GitHub was not told so.
      isPrerelease: json['prerelease'] == true || version.contains('-'),
      apkUrl: apkUrl,
      apkSizeBytes: apkSize,
      apkSha256: apkSha256,
      apkAssetsByAbi: byAbi,
    );
  }
}
