import '../models/ocr_line.dart';

/// Raw-text vision contract. Kept unchanged so the existing cloud → ML Kit
/// path and its tests keep working.
abstract class IVisionExtractor {
  /// Extracts text from an image file at the given [imagePath].
  Future<String> extractText(String imagePath);
}

/// Richer contract for engines that can return per-line boxes/confidence.
///
/// Both the ML Kit adapter and the native PP-OCRv6 runner implement this so
/// `FootballOcrParser` can align home/away columns from positions instead of
/// guessing from a flat text dump.
abstract class IStructuredVisionExtractor {
  /// Returns structured lines for the image at [imagePath].
  ///
  /// [requestId] lets callers cancel a superseded native job; engines that
  /// cannot cancel simply ignore it and callers still guard on session id.
  Future<OcrResult> extractStructured(String imagePath, {String? requestId});

  /// Best-effort cancellation of an in-flight [requestId].
  Future<void> cancelStructured(String requestId);
}
