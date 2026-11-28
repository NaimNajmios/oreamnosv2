// OCR primitives shared by every local vision engine.
//
// Kept deliberately plain (no Freezed/codegen) so that both the ML Kit
// adapter and the native PP-OCRv6 MethodChannel can produce the same shape
// without dragging platform types into the domain layer.

/// Axis-aligned text box in image pixel coordinates.
class OcrBox {
  const OcrBox(this.left, this.top, this.right, this.bottom);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;

  /// True when [other] sits on roughly the same text row as this box.
  bool sameRow(OcrBox other, {double tolerance = 8.0}) =>
      (centerY - other.centerY).abs() <= tolerance;

  factory OcrBox.fromJson(Map<String, dynamic> json) {
    final values = json['box'];
    if (values is List && values.length >= 4) {
      return OcrBox(
        _num(values[0]),
        _num(values[1]),
        _num(values[2]),
        _num(values[3]),
      );
    }
    return OcrBox(
      _num(json['left']),
      _num(json['top']),
      _num(json['right']),
      _num(json['bottom']),
    );
  }

  Map<String, dynamic> toJson() => {
    'left': left,
    'top': top,
    'right': right,
    'bottom': bottom,
  };

  static double _num(Object? value) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? 0.0;
}

/// One recognized text line.
class OcrLine {
  const OcrLine({required this.text, this.box, this.confidence});

  final String text;
  final OcrBox? box;
  final double? confidence;

  /// Runs below this threshold are surfaced as editable drafts, never as
  /// confirmed numbers (OCR confuses 3/8 and drops `%` on stylized graphics).
  static const double lowConfidenceThreshold = 0.6;

  bool get isLowConfidence =>
      confidence != null && confidence! < lowConfidenceThreshold;

  factory OcrLine.fromJson(Map<String, dynamic> json) => OcrLine(
    text: (json['text'] as String? ?? '').trim(),
    box: json['box'] == null ? null : OcrBox.fromJson(json),
    confidence: json['confidence'] == null
        ? null
        : (json['confidence'] is num
              ? (json['confidence'] as num).toDouble()
              : double.tryParse('${json['confidence']}')),
  );

  Map<String, dynamic> toJson() => {
    'text': text,
    if (box != null) 'box': box!.toJson(),
    if (confidence != null) 'confidence': confidence,
  };
}

/// Result of a local OCR pass, independent of which engine produced it.
class OcrResult {
  const OcrResult({
    required this.lines,
    required this.rawText,
    required this.engine,
    this.elapsedMs = 0,
  });

  final List<OcrLine> lines;
  final String rawText;
  final String engine;
  final int elapsedMs;

  bool get isEmpty => rawText.trim().isEmpty && lines.isEmpty;

  factory OcrResult.fromJson(Map<String, dynamic> json) {
    final rawLines = json['lines'];
    final lines = <OcrLine>[];
    if (rawLines is List) {
      for (final entry in rawLines) {
        if (entry is Map<String, dynamic>) {
          lines.add(OcrLine.fromJson(entry));
        } else if (entry is Map) {
          lines.add(OcrLine.fromJson(entry.cast<String, dynamic>()));
        }
      }
    }
    return OcrResult(
      lines: lines,
      rawText: json['rawText'] as String? ?? '',
      engine: json['engine'] as String? ?? 'unknown',
      elapsedMs: json['elapsedMs'] is num
          ? (json['elapsedMs'] as num).toInt()
          : int.tryParse('${json['elapsedMs']}') ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'lines': [for (final line in lines) line.toJson()],
    'rawText': rawText,
    'engine': engine,
    'elapsedMs': elapsedMs,
  };
}
