import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oreamnos/data/services/background_generation_guard.dart';
import 'package:oreamnos/data/services/log_service.dart';

/// The generation keep-alive must acquire exactly one Android foreground
/// service while a request is in flight, release it on every terminal state,
/// and never attempt a background start (Android 12+ throws for those).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');

  late List<MethodCall> calls;
  late LogService log;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    // The plugin's platform instance is normally registered by the generated
    // plugin registrant, which does not run in a unit test.
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    log = LogService(prefs);

    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  NotificationBackgroundGenerationGuard buildGuard({
    AppLifecycleState? lifecycle = AppLifecycleState.resumed,
  }) {
    return NotificationBackgroundGenerationGuard(
      log,
      lifecycleState: () => lifecycle,
    );
  }

  List<String> methods() => calls.map((c) => c.method).toList();

  test(
    'begin starts a dataSync foreground service with a silent row',
    () async {
      final guard = buildGuard();

      await guard.begin(label: 'Generating post…');

      expect(guard.isActive, isTrue);
      expect(methods(), ['startForegroundService']);

      final arguments = calls.single.arguments as Map<Object?, Object?>;
      final notification =
          arguments['notificationData'] as Map<Object?, Object?>;
      expect(notification['id'], 1002);
      expect(notification['title'], 'Generating post…');
      // Never the pasted source or a credential.
      expect(notification['body'], isNot(contains('http')));

      final details =
          notification['platformSpecifics'] as Map<Object?, Object?>;
      expect(details['ongoing'], isTrue);
      expect(details['importance'], 2); // Importance.low
      expect(details['playSound'], isFalse);
      expect(arguments['foregroundServiceTypes'], [1]); // dataSync
      // Not sticky: a null-intent restart would crash the plugin service.
      expect(
        arguments['startType'],
        2,
      ); // AndroidServiceStartType.startNotSticky
    },
  );

  test('end stops the service once and is idempotent', () async {
    final guard = buildGuard();
    await guard.begin(label: 'Generating post…');
    calls.clear();

    await guard.end();
    await guard.end();

    expect(guard.isActive, isFalse);
    expect(methods(), ['stopForegroundService']);
  });

  test('end without begin does not touch the platform', () async {
    final guard = buildGuard();

    await guard.end();

    expect(guard.isActive, isFalse);
    expect(calls, isEmpty);
  });

  test(
    'a terminal state during a pending start still stops the service',
    () async {
      final gate = Completer<void>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if (call.method == 'startForegroundService') await gate.future;
            return null;
          });
      final guard = buildGuard();

      final starting = guard.begin(label: 'Generating post…');
      // The generation settles before the platform start returns.
      await guard.end();
      gate.complete();
      await starting;

      expect(guard.isActive, isFalse);
      expect(methods(), ['startForegroundService', 'stopForegroundService']);
    },
  );

  test('begin is skipped while the app is backgrounded', () async {
    final guard = buildGuard(lifecycle: AppLifecycleState.paused);

    await guard.begin(label: 'Generating post…');

    expect(guard.isActive, isFalse);
    expect(calls, isEmpty);
  });

  test('begin is skipped while the app is hidden', () async {
    final guard = buildGuard(lifecycle: AppLifecycleState.hidden);

    await guard.begin(label: 'Generating post…');

    expect(guard.isActive, isFalse);
    expect(calls, isEmpty);
  });

  test('begin is allowed while the app is inactive (still visible)', () async {
    final guard = buildGuard(lifecycle: AppLifecycleState.inactive);

    await guard.begin(label: 'Researching the web…');

    expect(guard.isActive, isTrue);
    expect(methods(), ['startForegroundService']);
  });

  test(
    'a rejected service start leaves the guard inactive and never throws',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            throw PlatformException(
              code: 'FOREGROUND_SERVICE_START_NOT_ALLOWED',
              message: 'startForegroundService() not allowed here',
            );
          });
      final guard = buildGuard();

      await expectLater(guard.begin(label: 'Generating post…'), completes);

      expect(guard.isActive, isFalse);
    },
  );

  test('non-Android platforms degrade to no keep-alive', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final guard = buildGuard();

    await guard.begin(label: 'Generating post…');

    expect(guard.isActive, isFalse);
    expect(calls, isEmpty);
  });
}
