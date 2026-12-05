import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import '../../domain/models/ocr_line.dart';
import '../../domain/services/vision_extractor.dart';
import 'local_ocr_model_manager.dart';
import 'log_service.dart';

/// Failure raised by the on-device PP-OCRv6 runner.
class LocalOcrException implements Exception {
  const LocalOcrException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => 'LocalOcrException: $message';
}

/// Opt-in local extractor backed by the Android `oreamnos_local_ocr`
/// MethodChannel and the on-device PP-OCRv6 small models.
///
/// The channel receives only a validated file path — never image bytes —
/// and returns ordered text lines with boxes/confidence. Diagnostics contain
/// timings and counts only: screenshot text is user data and is never logged.
@LazySingleton(as: IStructuredVisionExtractor)
class LocalOcrExtractor implements IStructuredVisionExtractor {
  LocalOcrExtractor(this._log, this._models);

  /// Injected logger. Kept as a dependency so tests can assert diagnostics
  /// without a full `getIt` setup.
  final LogService _log;

  /// Owns the one-time, checksum-verified model download.
  final LocalOcrModelManager _models;

  static const MethodChannel channel = MethodChannel('oreamnos_local_ocr');
  static const Duration inferenceTimeout = Duration(seconds: 30);
  static const int maxImageBytes = 25 * 1024 * 1024;
  static const Set<String> allowedExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
  };

  int _requestCounter = 0;

  String _nextRequestId() =>
      'ocr-${DateTime.now().microsecondsSinceEpoch}-${_requestCounter++}';

  @override
  Future<OcrResult> extractStructured(
    String imagePath, {
    String? requestId,
  }) async {
    final id = requestId ?? _nextRequestId();
    _validate(imagePath);

    final stopwatch = Stopwatch()..start();
    try {
      // First use downloads ~30 MB of models and then works fully offline.
      final models = await _models.ensureInstalled();
      // Warm the graphs on the native daemon thread so subsequent scans skip
      // session setup. Never block this scan on it.
      unawaited(
        channel
            .invokeMethod<void>('prewarm', {
              'detPath': models.detPath,
              'recPath': models.recPath,
              'labelsPath': models.labelsPath,
            })
            .then<void>((_) {}, onError: (_) {}),
      );
      final reply = await channel
          .invokeMapMethod<String, Object>('extract', {
            'path': imagePath,
            'requestId': id,
            'detPath': models.detPath,
            'recPath': models.recPath,
            'labelsPath': models.labelsPath,
          })
          .timeout(
            inferenceTimeout,
            onTimeout: () async {
              await cancelStructured(id);
              throw const LocalOcrException(
                'Local OCR timed out. Try a smaller or clearer image.',
                code: 'TIMEOUT',
              );
            },
          );
      if (reply == null) {
        throw const LocalOcrException(
          'Local OCR returned no result.',
          code: 'EMPTY_REPLY',
        );
      }

      final result = OcrResult.fromJson(reply);
      _log.info(
        'Local OCR complete: engine=${result.engine} '
        'lines=${result.lines.length} ms=${stopwatch.elapsedMilliseconds}',
        tag: 'LocalOcr',
      );
      if (result.isEmpty) {
        _log.warning(
          'Local OCR found no text: ms=${stopwatch.elapsedMilliseconds}',
          tag: 'LocalOcr',
        );
      }
      return result;
    } on MissingPluginException {
      throw const LocalOcrException(
        'Local OCR is unavailable on this device.',
        code: 'UNAVAILABLE',
      );
    } on PlatformException catch (e) {
      _log.error(
        'Local OCR failed: code=${e.code} ms=${stopwatch.elapsedMilliseconds}',
        tag: 'LocalOcr',
      );
      throw LocalOcrException(_friendlyMessage(e.code), code: e.code);
    } on LocalOcrException {
      rethrow;
    } catch (e) {
      _log.error(
        'Local OCR failed unexpectedly: ${e.runtimeType} '
        'ms=${stopwatch.elapsedMilliseconds}',
        tag: 'LocalOcr',
      );
      throw const LocalOcrException(
        'Local OCR failed unexpectedly.',
        code: 'UNKNOWN',
      );
    }
  }

  @override
  Future<void> cancelStructured(String requestId) async {
    _models.cancel();
    try {
      await channel.invokeMethod<void>('cancel', {'requestId': requestId});
    } on MissingPluginException {
      // Channel not registered (tests / unsupported platform): no-op.
    } catch (_) {
      // Cancellation is best-effort; callers still guard on session id.
    }
  }

  void _validate(String imagePath) {
    if (imagePath.trim().isEmpty) {
      throw const LocalOcrException('No image was selected.', code: 'NO_PATH');
    }
    final lower = imagePath.toLowerCase();
    if (!allowedExtensions.any(lower.endsWith)) {
      throw const LocalOcrException(
        'This image format cannot be scanned locally.',
        code: 'BAD_FORMAT',
      );
    }
    final file = File(imagePath);
    if (!file.existsSync()) {
      throw const LocalOcrException(
        'The selected image no longer exists.',
        code: 'MISSING_FILE',
      );
    }
    if (file.lengthSync() > maxImageBytes) {
      throw const LocalOcrException(
        'Image is too large to scan locally.',
        code: 'TOO_LARGE',
      );
    }
  }

  static String _friendlyMessage(String code) {
    switch (code) {
      case 'MODEL_MISSING':
        return 'The local OCR models are not installed on this device.';
      case 'DECODE_FAILED':
        return 'The image could not be decoded. Try another screenshot.';
      case 'CANCELLED':
        return 'The scan was cancelled.';
      default:
        return 'Local OCR could not read this image.';
    }
  }
}
