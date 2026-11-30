/// Vision extraction mode (Android OcrInputSheet parity).
///
/// `onDeviceOnly` remains the original ML Kit floor (persisted pref value is
/// kept for backwards compatibility). `ppOcrOnly` is an explicit opt-in to
/// the heavier on-device PP-OCRv6 small models; it is never entered by the
/// default Auto chain.
enum VisionMode {
  auto,
  onDeviceOnly,
  ppOcrOnly,
  localVlm;

  bool get isLocal => this != auto;
  bool get isPpOcr => this == ppOcrOnly;

  /// Opt-in on-device generative vision (LiteRT-LM, Gemma E2B). Unlike the
  /// OCR modes this downloads a multi-GB model once and is never part of Auto.
  bool get isLocalVlm => this == localVlm;

  static VisionMode fromString(String? value) {
    return VisionMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => VisionMode.auto,
    );
  }
}
