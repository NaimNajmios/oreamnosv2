import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:injectable/injectable.dart';
import 'package:oreamnos/domain/models/ocr_line.dart';
import 'package:oreamnos/domain/services/football_ocr_parser.dart';
import 'package:oreamnos/domain/services/vision_extractor.dart';

/// On-device OCR floor: unlimited, offline, $0 forever.
///
/// Last hop of the $0 vision chain — never fails on quota and never
/// sends bytes off-device. Also implements [IStructuredVisionExtractor] so
/// `FootballOcrParser` can use ML Kit boxes when an image needs column
/// alignment without opting into the heavier PP-OCRv6 engine.
@LazySingleton(as: IVisionExtractor)
class MLKitVisionExtractor
    implements IVisionExtractor, IStructuredVisionExtractor {
  @override
  Future<String> extractText(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      if (result.text.trim().isEmpty) return '';
      return FootballOcrParser.formatForPrompt(result.text, addHeader: true);
    } finally {
      await recognizer.close();
    }
  }

  @override
  Future<OcrResult> extractStructured(
    String imagePath, {
    String? requestId,
  }) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final stopwatch = Stopwatch()..start();
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      final lines = <OcrLine>[];
      for (final block in result.blocks) {
        for (final line in block.lines) {
          final box = line.boundingBox;
          lines.add(
            OcrLine(
              text: line.text.trim(),
              box: box.isEmpty
                  ? null
                  : OcrBox(
                      box.left.toDouble(),
                      box.top.toDouble(),
                      box.right.toDouble(),
                      box.bottom.toDouble(),
                    ),
              confidence: line.confidence,
            ),
          );
        }
      }
      lines.sort((a, b) {
        final ay = a.box?.top ?? 0;
        final by = b.box?.top ?? 0;
        return ay.compareTo(by);
      });
      return OcrResult(
        lines: lines,
        rawText: result.text,
        engine: 'mlkit-latin',
        elapsedMs: stopwatch.elapsedMilliseconds,
      );
    } finally {
      await recognizer.close();
    }
  }

  @override
  Future<void> cancelStructured(String requestId) async {
    // ML Kit runs through its own plugin channel; new-session guards in
    // GenerateViewModel ignore superseded results instead.
  }
}
