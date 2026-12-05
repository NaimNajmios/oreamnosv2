import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/services/local_ocr_extractor.dart';
import 'package:oreamnos/data/services/local_ocr_model_manager.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('oreamnos_local_ocr');
  late LocalOcrExtractor extractor;
  late Directory tempDir;
  late String imagePath;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    extractor = LocalOcrExtractor(
      LogService(prefs),
      FakeOcrModelManager(
        const OcrModelPaths(
          detPath: '/models/det.onnx',
          recPath: '/models/rec.onnx',
          labelsPath: '/models/ocr_labels.txt',
        ),
      ),
    );

    tempDir = await Directory.systemTemp.createTemp('oreamnos_ocr_test');
    final file = File('${tempDir.path}\\sample.jpg');
    await file.writeAsBytes(<int>[0xFF, 0xD8, 0xFF, 0xD9]);
    imagePath = file.path;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  void mockHandler(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) => handler(call));
  }

  test('returns structured lines and passes a validated path', () async {
    final calls = <MethodCall>[];
    mockHandler((call) async {
      calls.add(call);
      if (call.method != 'extract') return null;
      return {
        'lines': [
          {
            'text': 'JDT 2 - 1 Selangor',
            'box': [0, 0, 100, 20],
            'confidence': 0.91,
          },
        ],
        'rawText': 'JDT 2 - 1 Selangor',
        'engine': 'ppocrv6-small-onnx',
        'elapsedMs': 123,
      };
    });

    final result = await extractor.extractStructured(
      imagePath,
      requestId: 'r1',
    );

    expect(result.engine, 'ppocrv6-small-onnx');
    expect(result.lines, hasLength(1));
    expect(result.lines.first.text, 'JDT 2 - 1 Selangor');
    expect(result.lines.first.box?.right, 100);
    expect(result.elapsedMs, 123);
    final extractCall = calls.firstWhere((c) => c.method == 'extract');
    expect(calls.any((c) => c.method == 'prewarm'), isTrue);
    expect(extractCall.arguments['path'], imagePath);
    expect(extractCall.arguments['requestId'], 'r1');
    expect(extractCall.arguments['detPath'], '/models/det.onnx');
    expect(extractCall.arguments['labelsPath'], '/models/ocr_labels.txt');
  });

  test('maps native error codes to friendly exceptions', () async {
    mockHandler((call) async {
      throw PlatformException(
        code: 'MODEL_MISSING',
        message: 'raw native detail',
      );
    });

    expect(
      () => extractor.extractStructured(imagePath, requestId: 'r2'),
      throwsA(
        isA<LocalOcrException>()
            .having((e) => e.code, 'code', 'MODEL_MISSING')
            .having(
              (e) => e.message,
              'message',
              contains('models are not installed'),
            ),
      ),
    );
  });

  test('rejects a missing file without calling native code', () async {
    var called = false;
    mockHandler((call) async {
      called = true;
      return null;
    });

    expect(
      () => extractor.extractStructured('C:\\missing\\image.jpg'),
      throwsA(
        isA<LocalOcrException>().having((e) => e.code, 'code', 'MISSING_FILE'),
      ),
    );
    expect(called, isFalse);
  });

  test('rejects unsupported image formats', () async {
    final txt = File('${tempDir.path}\\notes.txt');
    await txt.writeAsString('not an image');

    expect(
      () => extractor.extractStructured(txt.path),
      throwsA(
        isA<LocalOcrException>().having((e) => e.code, 'code', 'BAD_FORMAT'),
      ),
    );
  });

  test('cancel is forwarded with the request id', () async {
    final calls = <MethodCall>[];
    mockHandler((call) async {
      calls.add(call);
      return null;
    });

    await extractor.cancelStructured('stale-scan');

    expect(calls.single.method, 'cancel');
    expect(calls.single.arguments['requestId'], 'stale-scan');
  });

  test(
    'surfaces model download failures without calling native code',
    () async {
      var called = false;
      mockHandler((call) async {
        called = true;
        return null;
      });
      final failing = LocalOcrExtractor(
        LogService(await SharedPreferences.getInstance()),
        FakeOcrModelManager(null),
      );

      expect(
        () => failing.extractStructured(imagePath),
        throwsA(
          isA<LocalOcrException>().having(
            (e) => e.code,
            'code',
            'MODEL_DOWNLOAD_FAILED',
          ),
        ),
      );
      expect(called, isFalse);
    },
  );
}

class FakeOcrModelManager extends LocalOcrModelManager {
  FakeOcrModelManager(this.paths);

  /// null means "first-use download failed".
  final OcrModelPaths? paths;

  @override
  Future<OcrModelPaths> ensureInstalled() async {
    if (paths == null) {
      throw const LocalOcrException(
        'Could not download the local OCR models.',
        code: 'MODEL_DOWNLOAD_FAILED',
      );
    }
    return paths!;
  }
}
