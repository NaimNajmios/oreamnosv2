import 'dart:convert';
import 'dart:math';

import 'package:charset/charset.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';

import 'extraction_models.dart';

/// A decoded, size-checked HTML response.
class FetchedPage {
  final String html;
  final String? contentType;
  final Uri finalUri;

  const FetchedPage({
    required this.html,
    required this.contentType,
    required this.finalUri,
  });
}

/// Fetches one URL as bytes and decodes with the declared charset.
///
/// Scrape requests opt out of the shared retry interceptor via `noRetry`:
/// retrying a 5xx four times with backoff is slow and pointless here.
class HtmlFetcher {
  HtmlFetcher([ApiClient? client]) : _client = client ?? getIt<ApiClient>();

  final ApiClient _client;

  static const Map<String, String> _desktopHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9,en;q=0.8,ms;q=0.7',
    'Upgrade-Insecure-Requests': '1',
  };

  static const Map<String, String> _mobileHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9,ms;q=0.7',
  };

  Future<FetchedPage> fetch(
    Uri uri, {
    bool mobile = false,
    CancelToken? cancelToken,
  }) async {
    final response = await _client.get<List<int>>(
      uri.toString(),
      options: Options(
        headers: mobile ? _mobileHeaders : _desktopHeaders,
        responseType: ResponseType.bytes,
        receiveTimeout: AppConstants.extractionFetchTimeout,
        extra: const {'noRetry': true, 'scrape': true},
      ),
      cancelToken: cancelToken,
    );

    final contentType = response.headers.value('content-type');
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const ExtractionException(ExtractionFailure.empty, 'Empty body');
    }
    if (bytes.length > AppConstants.maxExtractionBodyBytes) {
      throw const ExtractionException(
        ExtractionFailure.tooLarge,
        'Body exceeds 3 MB',
      );
    }

    final html = _decode(bytes, contentType);
    final mime = contentType?.split(';').first.trim().toLowerCase();
    final isHtml =
        mime == 'text/html' ||
        mime == 'application/xhtml+xml' ||
        ((mime == null || mime.isEmpty || mime == 'application/octet-stream') &&
            _looksLikeHtml(html));
    if (!isHtml) {
      throw ExtractionException(
        ExtractionFailure.nonHtml,
        'Content-Type: $contentType',
      );
    }

    return FetchedPage(
      html: html,
      contentType: contentType,
      finalUri: response.realUri.isScheme('') ? uri : response.realUri,
    );
  }

  static String _decode(List<int> bytes, String? contentType) {
    final charsetName =
        _charsetFromContentType(contentType) ?? _charsetFromMeta(bytes);
    final encoding =
        (charsetName == null ? null : Charset.getByName(charsetName)) ?? utf8;
    var text = encoding.decode(bytes);
    if (text.startsWith('\uFEFF')) text = text.substring(1);
    return text;
  }

  static String? _charsetFromContentType(String? value) {
    if (value == null) return null;
    for (final part in value.split(';').skip(1)) {
      final kv = part.trim().split('=');
      if (kv.length == 2 && kv[0].trim().toLowerCase() == 'charset') {
        final name = kv[1].trim().replaceAll('"', '');
        if (name.isNotEmpty) return name;
      }
    }
    return null;
  }

  static String? _charsetFromMeta(List<int> bytes) {
    final head = latin1.decode(bytes.sublist(0, min(bytes.length, 4096)));
    final direct = RegExp(
      r'''<meta[^>]*charset\s*=\s*["']?\s*([\w-]+)''',
      caseSensitive: false,
    ).firstMatch(head)?.group(1);
    if (direct != null) return direct;
    final httpEquiv = RegExp(
      r'''<meta[^>]*http-equiv\s*=\s*["']?content-type["']?[^>]*content\s*=\s*["'][^"']*charset\s*=\s*([\w-]+)''',
      caseSensitive: false,
    ).firstMatch(head)?.group(1);
    return httpEquiv;
  }

  static bool _looksLikeHtml(String text) {
    final head = text.trimLeft().toLowerCase();
    return head.startsWith('<') ||
        head.startsWith('<!doctype') ||
        head.startsWith('<?xml');
  }

  static void describeFailure(ExtractionException e, String url) {
    debugPrint('Web extraction ${e.failure.name} for $url: ${e.message}');
  }
}
