import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';

import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/background_generation_guard.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/domain/models/vision_failure.dart';

import 'gemma_vision_extractor.dart';

/// Download progress for the multi-GB on-device vision model.
class GemmaDownloadProgress {
  const GemmaDownloadProgress(this.received, this.total);

  final int received;
  final int total;

  double get fraction => total <= 0 ? 0 : (received / total).clamp(0.0, 1.0);
  int get percent => (fraction * 100).round();

  @override
  String toString() => '$percent% ($received / $total bytes)';
}

/// Resolved model file plus install/preflight state.
class GemmaModelInfo {
  const GemmaModelInfo({
    required this.path,
    required this.exists,
    required this.sizeBytes,
    required this.expectedBytes,
    required this.pinnedSha256,
  });

  final String path;
  final bool exists;
  final int sizeBytes;
  final int expectedBytes;
  final String? pinnedSha256;

  bool get isInstalled => exists && sizeBytes == expectedBytes;
}

/// Downloads, verifies and owns the on-device vision model.
///
/// The model is NEVER bundled in the APK. It is fetched once into the app
/// support directory, verified by size and SHA-256, then reused offline.
///
/// Model: `litert-community/gemma-4-E2B-it-litert-lm` (Gemma license), pinned
/// to the Google AI Edge Gallery commit. Image input, 32K context, ~2.59 GB.
/// Gemma 3n E2B is intentionally not the default: its HF repo is gated and
/// returns HTTP 401 without a user token, so it cannot be downloaded in-app.
@lazySingleton
class GemmaModelManager {
  GemmaModelManager(this._prefs, this._device);

  final PreferencesService _prefs;
  final GemmaVisionExtractor _device;

  static const String modelId = 'litert-community/gemma-4-E2B-it-litert-lm';
  static const String modelFile = 'gemma-4-E2B-it.litertlm';
  static const String commitHash = '6e5c4f1e395deb959c494953478fa5cec4b8008f';

  /// From the Google AI Edge Gallery model allowlist (1_0_20.json).
  static const int expectedBytes = 2588147712;
  static const int minDeviceMemoryGb = 8;

  /// Model file plus headroom for the engine's buffers while loading.
  static const int requiredFreeBytes = expectedBytes + (512 * 1024 * 1024);

  /// Set this to the verified digest after recording it once on a trusted
  /// device. Until then the first size-checked download is pinned in prefs
  /// (trust on first use) and every later download must match that pin.
  static const String pinnedSha256 = '';

  static String get modelUrl =>
      'https://huggingface.co/$modelId/resolve/$commitHash/$modelFile';

  CancelToken? _activeDownload;
  bool _cancelRequested = false;

  Future<String> _modelPath() async {
    final dir = await getApplicationSupportDirectory();
    final gemma = Directory('${dir.path}${Platform.pathSeparator}gemma');
    // The PP-OCR manager creates its directory the same way. Without this,
    // the very first write fails with "No such file or directory".
    if (!gemma.existsSync()) await gemma.create(recursive: true);
    return '${gemma.path}${Platform.pathSeparator}$modelFile';
  }

  /// Breadcrumbs only — never a path, digest, prompt or screenshot text.
  void _log(String message) {
    try {
      if (getIt.isRegistered<LogService>()) {
        getIt<LogService>().info(message, tag: 'GemmaModel');
      }
    } catch (_) {}
  }

  /// Cancels any in-flight download (best effort).
  void cancel() {
    _cancelRequested = true;
    final token = _activeDownload;
    _activeDownload = null;
    if (token != null && !token.isCancelled) {
      token.cancel('Model download cancelled');
    }
  }

  Future<GemmaModelInfo> status() async {
    final file = File(await _modelPath());
    final exists = file.existsSync();
    return GemmaModelInfo(
      path: file.path,
      exists: exists,
      sizeBytes: exists ? file.lengthSync() : 0,
      expectedBytes: expectedBytes,
      pinnedSha256: pinnedSha256.isNotEmpty
          ? pinnedSha256
          : _prefs.gemmaVisionModelSha256,
    );
  }

  /// Returns the absolute model path, downloading and verifying when needed.
  Future<String> ensureInstalled({
    void Function(GemmaDownloadProgress progress)? onProgress,
  }) async {
    _cancelRequested = false;
    _log('ensureInstalled: start');
    final info = await status();
    if (info.isInstalled) {
      _log('already installed');
      return info.path;
    }

    final device = await _device.deviceInfo();
    if (!device.supported || !device.isAndroid || !device.isArm64) {
      throw VisionException(
        VisionFailureCode.unsupported,
        device.reason ?? 'Unsupported device for on-device vision.',
      );
    }
    if (device.totalMemoryGb > 0 && device.totalMemoryGb < minDeviceMemoryGb) {
      throw const VisionException(
        VisionFailureCode.insufficientMemory,
        'On-device vision needs at least $minDeviceMemoryGb GB of RAM.',
      );
    }
    if (device.freeStorageBytes > 0 &&
        device.freeStorageBytes < requiredFreeBytes) {
      throw const VisionException(
        VisionFailureCode.insufficientStorage,
        'On-device vision needs about 3 GB free storage.',
      );
    }

    _log(
      'preflight ok: ram=${device.totalMemoryGb}GB '
      'free=${device.freeStorageBytes}',
    );
    // A multi-GB download must survive the app being minimized: reuse the
    // existing dataSync foreground service so the process stays foregrounded.
    BackgroundGenerationGuard? guard;
    if (getIt.isRegistered<BackgroundGenerationGuard>()) {
      guard = getIt<BackgroundGenerationGuard>();
      await guard.begin(label: 'Downloading AI vision model');
      _log('keep-alive acquired');
    }
    try {
      await _download(File(info.path), onProgress);
    } finally {
      await guard?.end();
    }

    final downloaded = File(info.path);
    if (!downloaded.existsSync() || downloaded.lengthSync() != expectedBytes) {
      downloaded.deleteSync();
      throw const VisionException(
        VisionFailureCode.modelDownloadFailed,
        'The downloaded model had an unexpected size.',
      );
    }
    _log('size ok, verifying checksum');
    await _verifyChecksum(downloaded);
    _log('model ready');
    return info.path;
  }

  /// Installs a `.litertlm` file the user picked themselves.
  ///
  /// The file is copied into the app support directory (never used in place,
  /// because the picker's cache can be cleared), then checked against the same
  /// size + SHA-256 pin as an in-app download.
  Future<String> installFromFile(
    String sourcePath, {
    void Function(GemmaDownloadProgress progress)? onProgress,
  }) async {
    _cancelRequested = false;
    final source = File(sourcePath);
    if (!sourcePath.toLowerCase().endsWith('.litertlm')) {
      throw const VisionException(
        VisionFailureCode.invalidOutput,
        'Choose a .litertlm model file.',
      );
    }
    if (!source.existsSync()) {
      throw const VisionException(
        VisionFailureCode.modelMissing,
        'The selected model file no longer exists.',
      );
    }
    final length = source.lengthSync();
    if (length != expectedBytes) {
      throw VisionException(
        VisionFailureCode.invalidOutput,
        'Expected $modelFile ($expectedBytes bytes), got $length bytes.',
      );
    }

    final targetPath = await _modelPath();
    final target = File(targetPath);
    final part = File('$targetPath.part');
    final alreadyInstalled = source.path == target.path;

    BackgroundGenerationGuard? guard;
    if (getIt.isRegistered<BackgroundGenerationGuard>()) {
      guard = getIt<BackgroundGenerationGuard>();
      await guard.begin(label: 'Importing AI vision model');
    }
    try {
      if (!alreadyInstalled) {
        final sink = part.openWrite(mode: FileMode.write);
        var copied = 0;
        var lastReport = DateTime.fromMillisecondsSinceEpoch(0);
        try {
          await for (final chunk in source.openRead()) {
            if (_cancelRequested) {
              throw const VisionException(
                VisionFailureCode.cancelled,
                'Model import was cancelled.',
              );
            }
            sink.add(chunk);
            copied += chunk.length;
            final now = DateTime.now();
            if (onProgress != null &&
                (now.difference(lastReport).inMilliseconds >= 250 ||
                    copied == expectedBytes)) {
              lastReport = now;
              onProgress(GemmaDownloadProgress(copied, expectedBytes));
            }
          }
        } finally {
          await sink.close();
        }
        if (copied != expectedBytes) {
          try {
            await part.delete();
          } catch (_) {}
          throw const VisionException(
            VisionFailureCode.invalidOutput,
            'The model file could not be read completely.',
          );
        }
      }

      await _verifyChecksum(alreadyInstalled ? target : part);
      if (!alreadyInstalled) {
        if (target.existsSync()) await target.delete();
        await part.rename(target.path);
      }
      return target.path;
    } finally {
      await guard?.end();
    }
  }

  /// Deletes the model and any partial download, reclaiming the storage.
  Future<void> delete() async {
    cancel();
    final path = await _modelPath();
    final part = File('$path.part');
    if (part.existsSync()) {
      try {
        await part.delete();
      } catch (_) {}
    }
    final model = File(path);
    if (model.existsSync()) {
      try {
        await model.delete();
      } catch (_) {}
    }
  }

  Future<void> _download(
    File target,
    void Function(GemmaDownloadProgress progress)? onProgress,
  ) async {
    final part = File('${target.path}.part');
    var start = 0;
    if (part.existsSync()) {
      final length = part.lengthSync();
      if (length > 0 && length < expectedBytes) start = length;
    }

    final token = CancelToken();
    _activeDownload = token;
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 180),
      ),
    );
    try {
      final response = await dio.get<ResponseBody>(
        modelUrl,
        cancelToken: token,
        options: Options(
          responseType: ResponseType.stream,
          headers: start > 0 ? {'Range': 'bytes=$start-'} : <String, String>{},
        ),
      );
      final body = response.data;
      if (body == null) {
        throw const VisionException(
          VisionFailureCode.modelDownloadFailed,
          'The model download returned no data.',
        );
      }
      _log('response status=${response.statusCode} resumeFrom=$start');
      // A 206 means the server honoured the Range; a 200 means it restarted,
      // so the partial file must be overwritten from zero.
      final append = start > 0 && response.statusCode == 206;
      if (!append) start = 0;

      final sink = part.openWrite(
        mode: append ? FileMode.append : FileMode.write,
      );
      var received = start;
      var lastReport = DateTime.fromMillisecondsSinceEpoch(0);
      try {
        await for (final chunk in body.stream) {
          if (_cancelRequested || token.isCancelled) {
            throw const VisionException(
              VisionFailureCode.cancelled,
              'Model download was cancelled.',
            );
          }
          if (chunk.isEmpty) continue;
          sink.add(chunk);
          received += chunk.length;
          // A 2.6 GB file arrives in hundreds of thousands of small chunks.
          // Throttle UI callbacks so the sheet cannot be rebuilt that often.
          final now = DateTime.now();
          if (onProgress != null &&
              (now.difference(lastReport).inMilliseconds >= 250 ||
                  received == expectedBytes)) {
            lastReport = now;
            onProgress(GemmaDownloadProgress(received, expectedBytes));
          }
        }
      } finally {
        await sink.close();
      }

      _log('stream complete: $received bytes');
      if (received != expectedBytes) {
        throw const VisionException(
          VisionFailureCode.modelDownloadFailed,
          'The model download was incomplete.',
        );
      }
      if (target.existsSync()) await target.delete();
      await part.rename(target.path);
    } on VisionException {
      rethrow;
    } on DioException catch (e) {
      if (_cancelRequested ||
          token.isCancelled ||
          e.type == DioExceptionType.cancel) {
        throw const VisionException(
          VisionFailureCode.cancelled,
          'Model download was cancelled.',
        );
      }
      throw const VisionException(
        VisionFailureCode.modelDownloadFailed,
        'Could not download the vision model.',
      );
    } catch (_) {
      throw const VisionException(
        VisionFailureCode.modelDownloadFailed,
        'Could not prepare the vision model for first use.',
      );
    } finally {
      if (identical(_activeDownload, token)) _activeDownload = null;
    }
  }

  Future<void> _verifyChecksum(File file) async {
    // Stream the digest: a 2.6 GB file must never be held in memory.
    final digest = await file.openRead().transform(sha256).first;
    final actual = digest.toString();

    if (actual.isEmpty) {
      throw const VisionException(
        VisionFailureCode.invalidOutput,
        'Could not verify the downloaded model.',
      );
    }
    final expected = pinnedSha256.isNotEmpty
        ? pinnedSha256
        : _prefs.gemmaVisionModelSha256;
    if (expected == null || expected.isEmpty) {
      await _prefs.setGemmaVisionModelSha256(actual);
    } else if (actual.toLowerCase() != expected.toLowerCase()) {
      file.deleteSync();
      throw const VisionException(
        VisionFailureCode.invalidOutput,
        'The downloaded model failed its integrity check.',
      );
    }
  }
}
