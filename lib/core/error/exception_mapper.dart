import 'dart:async';

import 'failures.dart';

/// The single place allowed to turn a thrown exception into a typed [Failure].
///
/// ViewModels must classify errors with `failure is ...`, never by matching
/// message text. Unknown exceptions are still stringified here as a last
/// resort; that is a message, not a classification signal.
Failure mapException(Object error) {
  if (error is Failure) return error;
  if (error is TimeoutException) {
    return NetworkFailure(
      error.message?.trim().isNotEmpty == true
          ? error.message!
          : 'Request timed out.',
    );
  }
  return UnknownFailure(error.toString());
}
