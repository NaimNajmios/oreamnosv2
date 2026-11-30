import 'package:oreamnos/config/constants.dart';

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
    final parsed = VisionMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => VisionMode.auto,
    );
    // A user who picked Gemma while it was available must not silently fall
    // into the cloud-first Auto chain — keep their screenshots on-device.
    if (!AppConstants.enableLocalVlm && parsed == VisionMode.localVlm) {
      return VisionMode.onDeviceOnly;
    }
    return parsed;
  }

  /// Modes offered in Settings and the scan sheet. Gemma is hidden while its
  /// feature flag is off, but PP-OCR and ML Kit stay fully available.
  static List<VisionMode> get selectable => AppConstants.enableLocalVlm
      ? VisionMode.values
      : VisionMode.values.where((m) => m != VisionMode.localVlm).toList();
}
