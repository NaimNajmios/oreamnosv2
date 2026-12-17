/// `push()` used to wrap every payload write and every receiver update in a
/// single `try`: one rejected key skipped all seven `updateWidget` calls, and
/// the one-shot warning logged only the first failure for the life of the
/// process — a broken push was invisible from the second attempt on. These
/// tests pin the isolation contract: every key is attempted, every provider
/// is still asked to re-render whatever did land, and each failing action
/// logs on its own throttle.
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oreamnos/data/services/home_widget_service.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/domain/models/home_widget_snapshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('home_widget');
  final savedKeys = <String>[];
  final updatedProviders = <String>[];
  var failingKey = '';

  setUp(() {
    savedKeys.clear();
    updatedProviders.clear();
    failingKey = '';
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = (call.arguments as Map?)?.cast<String, dynamic>();
          if (call.method == 'saveWidgetData') {
            final id = args!['id'] as String;
            savedKeys.add(id);
            if (id == failingKey) {
              throw PlatformException(
                code: 'write_failed',
                message: 'simulated',
              );
            }
            return true;
          }
          if (call.method == 'updateWidget') {
            updatedProviders.add(args!['qualifiedAndroidName'] as String);
            return true;
          }
          // schedule/cancel refreshes: any non-empty reply keeps the future happy.
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  HomeWidgetSnapshot snapshot() => HomeWidgetSnapshot(
    updatedAt: DateTime(2026),
    nextSnippet: 'Next up',
    nextPage: 'Football Malaysia',
    nextAt: null,
    nextIsStory: false,
    scheduledCount: 0,
    draftCount: 0,
    quotaJson: '[]',
    pageName: 'Football Malaysia',
    pageConnected: true,
    pageExpired: false,
    palette: const HomeWidgetPalette(
      surface: 0xFF1C1C1C,
      onSurface: 0xFFFFFFFF,
      muted: 0xFFB0B3B8,
      primary: 0xFF0095F6,
      warning: 0xFFF59E0B,
      error: 0xFFFF5252,
    ),
    activeProvider: 'gemini',
    fallbackProvider: 'groq',
  );

  Future<(HomeWidgetService, LogService)> service() async {
    final log = LogService(await SharedPreferences.getInstance());
    final homeWidget = HomeWidgetService(log)..debugPlatformOverride = true;
    return (homeWidget, log);
  }

  int warnings(LogService log, String needle) => log.logs
      .where((entry) => entry.tag == 'Widget' && entry.message.contains(needle))
      .length;

  test(
    'a rejected payload key does not stop the other keys or providers',
    () async {
      final (homeWidget, _) = await service();
      final payload = snapshot();
      failingKey = payload.toMap().keys.first;

      final ok = await homeWidget.push(payload);

      expect(ok, isFalse);
      expect(
        savedKeys,
        payload.toMap().keys,
        reason: 'every key must still be attempted after one fails',
      );
      expect(
        updatedProviders,
        HomeWidgetService.providers,
        reason: 'all seven receivers must re-render whatever did land',
      );
    },
  );

  test('a clean push writes every key and updates every provider', () async {
    final (homeWidget, _) = await service();
    final payload = snapshot();

    final ok = await homeWidget.push(payload);

    expect(ok, isTrue);
    expect(savedKeys, payload.toMap().keys);
    expect(updatedProviders, HomeWidgetService.providers);
  });

  test('the same failing action logs once; a new action logs again', () async {
    final (homeWidget, log) = await service();
    final payload = snapshot();
    final keys = payload.toMap().keys.toList();

    failingKey = keys.first;
    await homeWidget.push(payload);
    await homeWidget.push(payload); // same action, inside the window
    expect(warnings(log, 'write payload key'), 1);

    failingKey = keys[1];
    await homeWidget.push(payload); // a different key is its own action
    expect(warnings(log, 'write payload key'), 2);
  });
}
