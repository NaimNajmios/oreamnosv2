import 'dart:async' show unawaited;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/di/injection.dart';

import 'domain/services/font_preflight.dart';
import 'data/services/log_service.dart';
import 'data/services/notification_service.dart';
import 'data/services/quick_settings_service.dart';

/// Funnels both framework and engine errors into the in-app debug log ring.
/// Installed before DI so a failure during startup is still captured, with a
/// debugPrint fallback for the window before [LogService] is registered.
void _installGlobalErrorHandlers() {
  FlutterError.onError = (FlutterErrorDetails details) {
    _recordUncaughtError(
      'Flutter',
      details.exception,
      details.stack,
      context: details.context?.toString(),
    );
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    _recordUncaughtError('Platform', error, stack);
    return true;
  };
}

void _recordUncaughtError(
  String source,
  Object error,
  StackTrace? stack, {
  String? context,
}) {
  // Logging must never mask the original failure or throw from an error
  // handler, hence the broad catch.
  try {
    if (getIt.isRegistered<LogService>()) {
      getIt<LogService>().error(
        'Uncaught $source error',
        error: error,
        stackTrace: stack,
        tag: 'GlobalError',
        details: context,
      );
      return;
    }
  } catch (_) {}
  debugPrint('Uncaught $source error: $error\n$stack');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _installGlobalErrorHandlers();

  // Purely diagnostic: it loads every bundled font just to feed a debugPrint,
  // so it must never block the first frame (and never runs in release).
  if (kDebugMode) {
    unawaited(
      FontPreflight.missingAssets().then((missing) {
        if (missing.isNotEmpty) {
          debugPrint('Card fonts missing from bundle: ${missing.join(', ')}');
        }
      }),
    );
  }

  await configureDependencies();

  // Keep this awaited: the plugin registers the tap callback in init(), and
  // app.dart requests permission in a microtask right after the first frame.
  try {
    await NotificationService().init();
  } catch (e) {
    debugPrint('Notification init error: $e');
  }

  runApp(const ProviderScope(child: OreamnosApp()));

  // Best-effort Quick Settings tile registration; already catches its own
  // PlatformException, but guard the rest so launch can never fail here.
  unawaited(
    QuickSettingsService.init().then<void>(
      (_) {},
      onError: (Object e) {
        debugPrint('QuickSettings init error: $e');
      },
    ),
  );
}
