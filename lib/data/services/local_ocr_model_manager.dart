import 'dart:io';

import 'package:dio/dio.dart';
import 'package:injectable/injectable.dart';
import 'package:path_provider/path_provider.dart';
import 'package:crypto/crypto.dart';

import 'local_ocr_extractor.dart';

/// Resolved on-device model files for the native PP-OCRv6 runner.
class OcrModelPaths {
  const OcrModelPaths({
    required this.detPath,
    required this.recPath,
    required this.labelsPath,
  });

  final String detPath;
  final String recPath;
  final String labelsPath;
}

/// Downloads and verifies the PP-OCRv6 small models on first local scan.
///
/// Kept out of the APK deliberately: the two ONNX graphs are ~29.6 MB and
/// the universal APK gate allows only a small delta. Files live in the app
/// support directory, are SHA-256 checked after every download, and are
/// reused offline on later scans.
@lazySingleton
class LocalOcrModelManager {
  static const String detUrl =
      'https://huggingface.co/PaddlePaddle/PP-OCRv6_small_det_onnx/resolve/main/inference.onnx';
  static const String recUrl =
      'https://huggingface.co/PaddlePaddle/PP-OCRv6_small_rec_onnx/resolve/main/inference.onnx';
  static const String labelsSourceUrl =
      'https://huggingface.co/PaddlePaddle/PP-OCRv6_small_rec_onnx/raw/main/inference.yml';

  static const String detSha256 =
      'd73e0058b7a8086bbd57f3d10b8bcd4ff95363f67e06e2762b5e814fe9c9410e';
  static const String recSha256 =
      '5435fd747c9e0efe15a96d0b378d5bd157e9492ed8fd80edf08f30d02fa24634';

  /// Lower bound for a real PP-OCRv6 character dictionary.
  static const int minLabelCount = 10000;

  CancelToken? _activeDownload;

  /// Cancels any in-flight model download (best effort).
  void cancel() {
    final token = _activeDownload;
    _activeDownload = null;
    if (token != null && !token.isCancelled) {
      token.cancel('Local OCR cancelled');
    }
  }

  Future<OcrModelPaths> ensureInstalled() async {
    final directory = await getApplicationSupportDirectory();
    final models = Directory('${directory.path}${Platform.pathSeparator}ocr');
    if (!models.existsSync()) {
      await models.create(recursive: true);
    }

    final det = File('${models.path}${Platform.pathSeparator}det.onnx');
    final rec = File('${models.path}${Platform.pathSeparator}rec.onnx');
    final labels = File(
      '${models.path}${Platform.pathSeparator}ocr_labels.txt',
    );

    final detOk = await _matches(det, detSha256);
    final recOk = await _matches(rec, recSha256);
    final labelsOk = await _labelsValid(labels);
    if (detOk && recOk && labelsOk) {
      return OcrModelPaths(
        detPath: det.path,
        recPath: rec.path,
        labelsPath: labels.path,
      );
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
      if (!detOk) {
        await _download(dio, detUrl, det, token);
        if (!await _matches(det, detSha256)) {
          det.deleteSync();
          throw const LocalOcrException(
            'The detection model failed its integrity check.',
            code: 'MODEL_CHECKSUM',
          );
        }
      }
      if (!recOk) {
        await _download(dio, recUrl, rec, token);
        if (!await _matches(rec, recSha256)) {
          rec.deleteSync();
          throw const LocalOcrException(
            'The recognition model failed its integrity check.',
            code: 'MODEL_CHECKSUM',
          );
        }
      }
      if (!labelsOk) {
        final yaml = await _downloadText(dio, labelsSourceUrl, token);
        final parsed = parseLabels(yaml);
        if (parsed.length < minLabelCount) {
          throw const LocalOcrException(
            'The OCR label dictionary could not be read.',
            code: 'MODEL_CHECKSUM',
          );
        }
        await labels.writeAsString(parsed.join('\n'), flush: true);
      }
    } on LocalOcrException {
      rethrow;
    } on DioException catch (e) {
      if (token.isCancelled || e.type == DioExceptionType.cancel) {
        throw const LocalOcrException(
          'Model download was cancelled.',
          code: 'CANCELLED',
        );
      }
      throw const LocalOcrException(
        'Could not download the local OCR models. '
        'Connect to the internet once, then scan offline.',
        code: 'MODEL_DOWNLOAD_FAILED',
      );
    } catch (_) {
      throw const LocalOcrException(
        'Could not prepare the local OCR models for first use.',
        code: 'MODEL_DOWNLOAD_FAILED',
      );
    } finally {
      if (identical(_activeDownload, token)) _activeDownload = null;
    }

    return OcrModelPaths(
      detPath: det.path,
      recPath: rec.path,
      labelsPath: labels.path,
    );
  }

  Future<bool> _matches(File file, String expected) async {
    if (!file.existsSync()) return false;
    try {
      // Stream the digest; the recognition graph is ~20 MB on disk.
      final digest = await file.openRead().transform(sha256).first;
      return digest.toString() == expected;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _labelsValid(File file) async {
    if (!file.existsSync()) return false;
    try {
      final lines = (await file.readAsString()).split('\n');
      // A cached file from before the space-class fix ends in a normal char;
      // force a refresh so devices don't keep decoding with a shifted table.
      return lines.length >= minLabelCount && lines.last == ' ';
    } catch (_) {
      return false;
    }
  }

  Future<void> _download(
    Dio dio,
    String url,
    File target,
    CancelToken token,
  ) async {
    final response = await dio.get<List<int>>(
      url,
      cancelToken: token,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data;
    if (bytes == null || bytes.isEmpty) {
      throw const LocalOcrException(
        'The model download returned no data.',
        code: 'MODEL_DOWNLOAD_FAILED',
      );
    }
    final partial = File('${target.path}.part');
    await partial.writeAsBytes(bytes, flush: true);
    if (target.existsSync()) target.deleteSync();
    await partial.rename(target.path);
  }

  Future<String> _downloadText(Dio dio, String url, CancelToken token) async {
    final response = await dio.get<String>(
      url,
      cancelToken: token,
      options: Options(responseType: ResponseType.plain),
    );
    return response.data ?? '';
  }

  /// Converts the character_dict block of PaddleOCR's inference.yml into the
  /// one-character-per-line file the native CTC decoder expects.
  static List<String> parseLabels(String yaml) {
    final chars = <String>[];
    var inPostProcess = false;
    for (final line in yaml.split(RegExp(r'\r?\n'))) {
      if (line.startsWith('PostProcess:')) {
        inPostProcess = true;
        continue;
      }
      if (!inPostProcess) continue;

      final match = RegExp(r'^\s*-\s?(.*)$').firstMatch(line);
      if (match == null) {
        if (line.trim().isNotEmpty && !line.startsWith(' ')) break;
        continue;
      }
      var value = match.group(1)!.trimRight();
      if (value == 'CTCLabelDecode' || value == 'DBPostProcess') continue;
      if (value.length >= 2 && value.startsWith("'") && value.endsWith("'")) {
        value = value.substring(1, value.length - 1).replaceAll("''", "'");
      }
      chars.add(value);
    }
    // PaddleOCR's CTCLabelDecode appends a space character after the YAML
    // character_dict. The exported head therefore has dict.length + 2 classes
    // (space + CTC blank); omitting it shifts every decoded index by one.
    if (!chars.contains(' ')) chars.add(' ');
    return chars;
  }
}
