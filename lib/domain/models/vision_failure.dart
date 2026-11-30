/// Failure taxonomy for the on-device vision engines.
///
/// Kept separate from the AI-provider [Failure] classes in `core/error` so a
/// missing local model or an unsupported device can never be mistaken for a
/// billable provider error (or silently retried against a paid model).
enum VisionFailureCode {
  unsupported,
  modelMissing,
  modelDownloadFailed,
  insufficientStorage,
  insufficientMemory,
  cancelled,
  timeout,
  inferenceFailed,
  invalidOutput,
}

/// Typed exception raised by local vision engines and the model manager.
class VisionException implements Exception {
  const VisionException(this.code, this.message);

  final VisionFailureCode code;
  final String message;

  bool get isCancellation => code == VisionFailureCode.cancelled;

  /// A short, user-facing message. Never contains a path, key or screenshot
  /// text — only the failure category.
  String get friendlyMessage => switch (code) {
    VisionFailureCode.unsupported =>
      'On-device AI vision is not available on this device.',
    VisionFailureCode.modelMissing =>
      'The vision model is not installed. Download it once to scan offline.',
    VisionFailureCode.modelDownloadFailed => 'Could not download the vision model. Check your connection and try again.',
    VisionFailureCode.insufficientStorage => 'Not enough free storage for the vision model. Free up space and try again.',
    VisionFailureCode.insufficientMemory =>
      'This device does not have enough memory for on-device AI vision.',
    VisionFailureCode.cancelled => 'The scan was cancelled.',
    VisionFailureCode.timeout =>
      'On-device vision timed out. Try a smaller or clearer screenshot.',
    VisionFailureCode.inferenceFailed =>
      'On-device vision could not read this image.',
    VisionFailureCode.invalidOutput =>
      'On-device vision returned an unexpected result.',
  };

  @override
  String toString() => 'VisionException(${code.name}): $message';
}
