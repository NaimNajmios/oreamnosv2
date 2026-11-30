import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oreamnos/data/services/notification_service.dart';

/// A "Post Ready" notification is a handoff: it must stay tappable after the
/// app is closed, and a tap that arrives during cold start must not be dropped
/// just because `app.dart` has not assigned `onAction` yet.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    // Each test starts with a clean handler state on the singleton.
    NotificationService().onAction = null;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    NotificationService().onAction = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  NotificationResponse response({
    String? payload = NotificationService.generatedPostPayload,
    String? actionId,
  }) {
    return NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      payload: payload,
      actionId: actionId,
    );
  }

  test('a cold-start tap is buffered then replayed once', () async {
    final service = NotificationService();
    final calls = <({String? payload, String? actionId})>[];

    // main.dart calls NotificationService.init() before runApp; the tap can
    // arrive before app.dart assigns the handler.
    await service.handleNotificationResponse(response(actionId: 'open_app'));

    service.onAction = (payload, actionId) async {
      calls.add((payload: payload, actionId: actionId));
    };
    await Future<void>.delayed(Duration.zero);

    expect(calls, hasLength(1));
    expect(calls.single.payload, NotificationService.generatedPostPayload);
    expect(calls.single.actionId, 'open_app');
  });

  test('a second response is not replayed twice', () async {
    final service = NotificationService();
    final calls = <String>[];

    await service.handleNotificationResponse(response());
    service.onAction = (payload, _) async {
      calls.add(payload ?? '');
    };
    await Future<void>.delayed(Duration.zero);
    await service.handleNotificationResponse(response());

    expect(calls, hasLength(2));
  });

  test('handler assigned first receives the tap immediately', () async {
    final service = NotificationService();
    final calls = <String>[];
    service.onAction = (payload, _) async {
      calls.add(payload ?? '');
    };

    await service.handleNotificationResponse(response());

    expect(calls, [NotificationService.generatedPostPayload]);
  });

  test('copy action keeps its actionId', () async {
    final service = NotificationService();
    final actions = <String?>[];
    service.onAction = (_, actionId) async {
      actions.add(actionId);
    };

    await service.handleNotificationResponse(response(actionId: 'copy_again'));

    expect(actions, ['copy_again']);
  });

  test(
    'completion notification is auto-cancelling, tappable and actionable',
    () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });

      await NotificationService().showGenerationCompleteNotification(
        'Post Ready',
        'Your AI-curated social media post has been generated successfully.',
      );

      expect(calls, hasLength(1));
      final call = calls.single;
      expect(call.method, 'show');
      final args = call.arguments as Map<Object?, Object?>;
      expect(args['id'], NotificationService.readyNotificationId);
      expect(args['payload'], NotificationService.generatedPostPayload);

      final details = args['platformSpecifics'] as Map<Object?, Object?>;
      expect(details['autoCancel'], isTrue);
      final actions = details['actions'] as List<Object?>;
      expect(actions.map((a) => (a as Map<Object?, Object?>)['id']).toList(), [
        'open_app',
        'copy_again',
      ]);
    },
  );
}
