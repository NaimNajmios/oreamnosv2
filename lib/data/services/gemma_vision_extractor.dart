import 'dart:io';

import 'package:flutter/services.dart';
import 'package:injectable/injectable.dart';

import 'package:oreamnos/domain/models/vision_failure.dart';

/// Capability snapshot reported by the native LiteRT-LM runner.
class GemmaDeviceInfo {
  const GemmaDeviceInfo({
    required this.isAndroid,
    required this.isArm64,
    required this.supported,
    required this.totalMemoryGb,
    required this.freeStorageBytes,
    this.reason,
  });

  final bool isAndroid;
  final bool isArm64;
  final bool supported;
  final int totalMemoryGb;
  final int freeStorageBytes;
  final String? reason;

  factory GemmaDeviceInfo.unsupported(String reason) => GemmaDeviceInfo(
    isAndroid: false,
    isArm64: false,
    supported: false,
    totalMemoryGb: 0,
    freeStorageBytes: 0,
    reason: reason,
  );

  factory GemmaDeviceInfo.fromJson(Map<String, dynamic> json) {
    return GemmaDeviceInfo(
      isAndroid: json['isAndroid'] == true,
      isArm64: json['isArm64'] == true,
      supported: json['supported'] == true,
      totalMemoryGb: json['totalMemoryGb'] is num
          ? (json['totalMemoryGb'] as num).toInt()
          : int.tryParse('${json['totalMemoryGb']}') ?? 0,
      freeStorageBytes: json['freeStorageBytes'] is num
          ? (json['freeStorageBytes'] as num).toInt()
          : int.tryParse('${json['freeStorageBytes']}') ?? 0,
      reason: json['reason'] as String?,
    );
  }
}

/// Result of one local multimodal extraction.
class GemmaTextResult {
  const GemmaTextResult({
    required this.text,
    required this.engine,
    this.elapsedMs = 0,
  });

  final String text;
  final String engine;
  final int elapsedMs;
}

/// Dart side of the `oreamnos_gemma_vision` MethodChannel.
///
/// Only a validated file path and the prompt cross the channel — image bytes
/// never leave the device, and no screenshot text is ever logged here.
@lazySingleton
class GemmaVisionExtractor {
  static const MethodChannel channel = MethodChannel('oreamnos_gemma_vision');
  static const Duration inferenceTimeout = Duration(minutes: 5);

  Future<GemmaDeviceInfo> deviceInfo() async {
    try {
      final reply = await channel.invokeMapMethod<String, Object>('info');
      if (reply == null) {
        return GemmaDeviceInfo.unsupported('No device info returned.');
      }
      return GemmaDeviceInfo.fromJson(reply);
    } on MissingPluginException {
      return GemmaDeviceInfo.unsupported(
        'Plugin unavailable on this platform.',
      );
    } catch (_) {
      return GemmaDeviceInfo.unsupported('Could not query device capability.');
    }
  }

  /// Free bytes on the device partition, or 0 when unknown.
  Future<int> freeStorageBytes() async => (await deviceInfo()).freeStorageBytes;

  /// Runs [prompt] over the image at [imagePath] using [modelPath].
  ///
  /// The native side runs inference on a single background thread and honours
  /// [requestId] cancellation; [inferenceTimeout] is the Dart-side backstop.
  Future<GemmaTextResult> extract({
    required String imagePath,
    required String modelPath,
    required String prompt,
    required String requestId,
  }) async {
    if (imagePath.trim().isEmpty || !File(imagePath).existsSync()) {
      throw const VisionException(
        VisionFailureCode.modelMissing,
        'The selected image no longer exists.',
      );
    }
    try {
      final reply = await channel
          .invokeMapMethod<String, Object>('extract', {
            'imagePath': imagePath,
            'modelPath': modelPath,
            'prompt': prompt,
            'requestId': requestId,
          })
          .timeout(
            inferenceTimeout,
            onTimeout: () async {
              await cancel(requestId);
              throw const VisionException(
                VisionFailureCode.timeout,
                'Local vision inference timed out.',
              );
            },
          );
      if (reply == null) {
        throw const VisionException(
          VisionFailureCode.invalidOutput,
          'Local vision returned no result.',
        );
      }
      return GemmaTextResult(
        text: reply['text'] as String? ?? '',
        engine: reply['engine'] as String? ?? 'litertlm',
        elapsedMs: reply['elapsedMs'] is num
            ? (reply['elapsedMs'] as num).toInt()
            : int.tryParse('${reply['elapsedMs']}') ?? 0,
      );
    } on VisionException {
      rethrow;
    } on MissingPluginException {
      throw const VisionException(
        VisionFailureCode.unsupported,
        'On-device AI vision is unavailable on this platform.',
      );
    } on PlatformException catch (e) {
      throw VisionException(_codeFromPlatform(e.code), e.message ?? e.code);
    } catch (_) {
      throw const VisionException(
        VisionFailureCode.inferenceFailed,
        'Local vision failed unexpectedly.',
      );
    }
  }

  Future<void> cancel(String requestId) async {
    try {
      await channel.invokeMethod<void>('cancel', {'requestId': requestId});
    } on MissingPluginException {
      // Not registered on this platform: no-op.
    } catch (_) {
      // Cancellation is best-effort; callers guard on session id.
    }
  }

  /// Releases the native engine so its several-GB model mapping is unmapped.
  Future<void> release() async {
    try {
      await channel.invokeMethod<void>('release');
    } on MissingPluginException {
      // No-op.
    } catch (_) {}
  }

  static VisionFailureCode _codeFromPlatform(String code) {
    return switch (code) {
      'MODEL_MISSING' => VisionFailureCode.modelMissing,
      'CANCELLED' => VisionFailureCode.cancelled,
      'INFERENCE_FAILED' => VisionFailureCode.inferenceFailed,
      'INVALID_OUTPUT' => VisionFailureCode.invalidOutput,
      'OUT_OF_MEMORY' => VisionFailureCode.insufficientMemory,
      'UNSUPPORTED' => VisionFailureCode.unsupported,
      _ => VisionFailureCode.inferenceFailed,
    };
  }
}
