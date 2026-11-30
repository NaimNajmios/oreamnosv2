import 'package:flutter/widgets.dart';

import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/notification_service.dart';

/// Injectable's generator cannot resolve an inline function type, so the
/// lifecycle reader is named explicitly. Callers can still pass a closure.
typedef LifecycleStateReader = AppLifecycleState? Function();

/// Keeps an in-flight AI generation alive while the app is backgrounded.
///
/// A Dart isolate keeps running when the app is merely minimized, but Android
/// treats that process as *cached*: it can be frozen (Android 12+) or reaped by
/// the low-memory killer, which stalls the request, the receive window and the
/// generation watchdog. An Android foreground service raises the process to
/// foreground priority for as long as the request is in flight.
///
/// This is a seam so the generate view model and the app shell stay testable
/// without touching platform channels.
abstract interface class BackgroundGenerationGuard {
  /// Whether a keep-alive is currently held.
  bool get isActive;

  /// Acquires the keep-alive, or updates its notification text when one is
  /// already held. Safe to call repeatedly.
  Future<void> begin({required String label});

  /// Releases the keep-alive. Safe to call when none is held.
  Future<void> end();
}

/// Android foreground-service implementation backed by
/// [NotificationService].
///
/// Never throws: a rejected start (Android 12+ forbids starting a foreground
/// service from the background, and some OEM builds refuse it outright) is
/// logged and generation continues with normal, unprotected priority.
/// Registered manually in [configureDependencies] because injectable cannot
/// resolve the optional function-typed constructor parameter.
class NotificationBackgroundGenerationGuard
    implements BackgroundGenerationGuard {
  NotificationBackgroundGenerationGuard(
    this._log, {
    LifecycleStateReader? lifecycleState,
  }) : _lifecycleState = lifecycleState ?? _bindingLifecycleState;

  final LogService _log;

  /// Read at [begin] time. Overridable so tests can exercise the background
  /// branch without driving the real binding.
  final LifecycleStateReader _lifecycleState;

  static AppLifecycleState? _bindingLifecycleState() =>
      WidgetsBinding.instance.lifecycleState;

  bool _active = false;

  /// Set by [end]. If the platform start is still in flight when the
  /// generation settles, the completion of [begin] must stop the service
  /// instead of leaving an ongoing "Generating…" row behind.
  bool _stopRequested = false;

  @override
  bool get isActive => _active;

  @override
  Future<void> begin({required String label}) async {
    _stopRequested = false;
    if (!_canStartFromCurrentLifecycle()) {
      // Starting here would throw ForegroundServiceStartNotAllowedException on
      // Android 12+. Skipping is correct: the app is already backgrounded, so
      // there is no visible moment left in which to acquire the service.
      _log.warning(
        'Skipped background generation guard: app is not in the foreground',
        tag: 'BackgroundGenerationGuard',
      );
      return;
    }

    try {
      final started = await NotificationService().startGenerationProgress(
        title: label,
        body: 'Running in the background — you can keep using your phone.',
      );
      if (_stopRequested) {
        // The request finished while the platform start was in flight.
        await NotificationService().stopGenerationProgress();
        _active = false;
        return;
      }
      _active = started;
      if (!_active) {
        _log.warning(
          'Background generation guard is unavailable on this platform/build',
          tag: 'BackgroundGenerationGuard',
        );
      }
    } catch (e) {
      _active = false;
      _log.warning(
        'Could not start the background generation guard',
        tag: 'BackgroundGenerationGuard',
        details: '$e',
      );
    }
  }

  @override
  Future<void> end() async {
    _stopRequested = true;
    if (!_active) return;
    _active = false;
    try {
      await NotificationService().stopGenerationProgress();
    } catch (e) {
      _log.warning(
        'Could not stop the background generation guard',
        tag: 'BackgroundGenerationGuard',
        details: '$e',
      );
    }
  }

  /// Android only allows a foreground-service start while the app has a
  /// visible (or at least resumed) state.
  bool _canStartFromCurrentLifecycle() {
    final state = _lifecycleState();
    if (state == null) return true;
    return state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
  }
}
