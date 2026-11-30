import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  /// Stable notification ids: repeated updates replace one row instead of
  /// stacking a new one per attempt.
  static const int _progressNotificationId = 1002;

  /// "Post Ready" row. Shared by every completion path.
  static const int readyNotificationId = 1003;

  /// "Generation Failed" row. Shared by every failure path.
  static const int failedNotificationId = 1004;

  static const String _generationChannelId = 'oreamnos_generation';

  /// Dedicated channel for the foreground-service row. It is deliberately
  /// separate from [_generationChannelId]: Android freezes a channel's
  /// importance at creation, so reusing the completion channel would demote
  /// "Post Ready" to the progress row's silent importance.
  static const String _progressChannelId = 'oreamnos_generation_progress';

  /// Marker payload for the "Post Ready" row. `app.dart` uses it to route the
  /// tap straight to the persisted post (including on a cold start).
  static const String generatedPostPayload = 'generated_post';

  /// Foreground services only exist on Android. Using the Flutter target
  /// platform (instead of `Platform.isAndroid`) keeps this testable through
  /// `debugDefaultTargetPlatformOverride`.
  bool get _isAndroid => defaultTargetPlatform == TargetPlatform.android;

  /// Callback for notification taps (tone chooser etc.) — set in `app.dart`.
  ///
  /// `NotificationService.init()` runs in `main()` before `runApp`, so the
  /// plugin can deliver a cached cold-start tap while this is still null. The
  /// setter replays that response once the handler is finally assigned.
  Future<void> Function(String? payload, String? actionId)? get onAction =>
      _onAction;

  set onAction(
    Future<void> Function(String? payload, String? actionId)? value,
  ) {
    _onAction = value;
    final pending = _pendingResponse;
    if (value == null || pending == null) return;
    _pendingResponse = null;
    unawaited(value(pending.payload, pending.actionId));
  }

  Future<void> Function(String? payload, String? actionId)? _onAction;
  NotificationResponse? _pendingResponse;

  Future<void> init() async {
    if (_isInitialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    final initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
      macOS: iosSettings,
    );

    await _notificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: handleNotificationResponse,
      onDidReceiveBackgroundNotificationResponse:
          _onBackgroundNotificationResponse,
    );
    _isInitialized = true;
  }

  /// Both the plugin callback and the unit tests feed responses through here.
  /// A response arriving before `app.dart` assigns [onAction] is buffered and
  /// replayed by the setter, so a cold-start tap is never silently dropped.
  @visibleForTesting
  Future<void> handleNotificationResponse(NotificationResponse details) async {
    final handler = _onAction;
    if (handler == null) {
      _pendingResponse = details;
      return;
    }
    await handler(details.payload, details.actionId);
  }

  @pragma('vm:entry-point')
  static void _onBackgroundNotificationResponse(NotificationResponse details) {
    // Background isolate tap — will be handled on next foreground init via payload.
    debugPrint(
      'bg notification response: ${details.payload} action ${details.actionId}',
    );
  }

  Future<bool> requestPermission() async {
    bool isTest = false;
    try {
      isTest = Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {}
    if (isTest) return true;

    final androidImplementation = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidImplementation != null) {
      final granted = await androidImplementation
          .requestNotificationsPermission();
      return granted ?? false;
    }

    final iosImplementation = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (iosImplementation != null) {
      final granted = await iosImplementation.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return false;
  }

  /// Completion/failure notification. [id] is stable per outcome so a second
  /// generation replaces the previous row instead of stacking another one.
  Future<void> showGenerationCompleteNotification(
    String title,
    String body, {
    int id = readyNotificationId,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _generationChannelId,
      'AI Generation',
      channelDescription: 'Notifications for completed AI content generations',
      importance: Importance.high,
      priority: Priority.high,
      // The post stays reachable after the app is closed, but the row removes
      // itself on tap instead of lingering until manually swiped away.
      autoCancel: true,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction('open_app', 'Open', showsUserInterface: true),
        AndroidNotificationAction(
          'copy_again',
          'Copy',
          showsUserInterface: false,
        ),
      ],
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notificationsPlugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
      payload: generatedPostPayload,
    );
  }

  // === Background share: tone chooser (quick chooser) ===

  Future<void> showToneChooserNotification(String shareText) async {
    // Persist later by caller if needed; payload carries truncated preview only.
    const androidDetails = AndroidNotificationDetails(
      'oreamnos_tone_chooser',
      'Choose Tone',
      channelDescription: 'Quick tone chooser for shared content',
      importance: Importance.high,
      priority: Priority.high,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction(
          'tone_formal',
          'Formal',
          showsUserInterface: false,
          cancelNotification: true,
        ),
        AndroidNotificationAction(
          'tone_casual',
          'Casual',
          showsUserInterface: false,
          cancelNotification: true,
        ),
      ],
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    // Payload carries shareText truncated to ~4k to stay within limits.
    final payload = shareText.length > 4000
        ? shareText.substring(0, 4000)
        : shareText;

    await _notificationsPlugin.show(
      id: 1001,
      title: 'Share to Oreamnos',
      body:
          'Tap Formal or Casual to curate — link will be scraped in background',
      notificationDetails: details,
      payload: payload,
    );
  }

  /// Starts (or updates) the Android foreground service that keeps an
  /// in-flight generation alive while the app is backgrounded.
  ///
  /// Must be called while the app is still visible: Android 12+ rejects a
  /// foreground-service start from the background with
  /// `ForegroundServiceStartNotAllowedException`. A rejection (or a missing
  /// plugin) is swallowed here — losing the keep-alive must never abort a
  /// generation that is otherwise healthy.
  /// Returns true when the service is actually running. A rejected start
  /// (Android 12+ forbids starting a foreground service from the background,
  /// and some OEM builds refuse it outright) or a non-Android platform returns
  /// false instead of throwing, so the caller can fall back to normal priority.
  Future<bool> startGenerationProgress({
    required String title,
    required String body,
  }) async {
    if (!_isAndroid) return false;
    try {
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return false;

      const androidDetails = AndroidNotificationDetails(
        _progressChannelId,
        'Generation in progress',
        channelDescription: 'Keeps a post generation running while the app is in the background',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        showProgress: true,
        indeterminate: true,
        onlyAlertOnce: true,
        playSound: false,
        enableVibration: false,
      );

      await android.startForegroundService(
        id: _progressNotificationId,
        title: title,
        body: body,
        notificationDetails: androidDetails,
        // Not sticky: a sticky restart after process death arrives with a null
        // intent, which the plugin's ForegroundService dereferences without a
        // check. The work dies with the isolate anyway, so there is nothing to
        // resume.
        startType: AndroidServiceStartType.startNotSticky,
        foregroundServiceTypes: const {
          AndroidServiceForegroundType.foregroundServiceTypeDataSync,
        },
      );
      return true;
    } catch (e) {
      debugPrint('Could not start the generation foreground service: $e');
      return false;
    }
  }

  /// Removes the foreground-service notification and drops the process back to
  /// normal priority. Safe to call when no service is running.
  Future<void> stopGenerationProgress() async {
    if (!_isAndroid) return;
    try {
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return;
      await android.stopForegroundService();
    } catch (e) {
      debugPrint('Could not stop the generation foreground service: $e');
    }
  }

  Future<void> showPostReadyNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _generationChannelId,
      'AI Generation',
      channelDescription: 'Notifications for completed AI content generations',
      importance: Importance.high,
      priority: Priority.high,
      autoCancel: true,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction('open_app', 'Open', showsUserInterface: true),
        AndroidNotificationAction(
          'copy_again',
          'Copy',
          showsUserInterface: false,
        ),
      ],
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
    await _notificationsPlugin.show(
      id: readyNotificationId,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
  }

  Future<void> showFailedNotification(String title, String body) async {
    const androidDetails = AndroidNotificationDetails(
      _generationChannelId,
      'AI Generation',
      channelDescription: 'Notifications for completed AI content generations',
      importance: Importance.high,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);
    await _notificationsPlugin.show(
      id: failedNotificationId,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  /// Schedules a lock-screen-safe reminder for a Page post going live.
  ///
  /// Only a generic title and the local scheduled time are shown — never the
  /// caption or any token. Inexact mode avoids the exact-alarm permission.
  Future<void> scheduleFacebookReminder({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    String payload = 'facebook_scheduled_post',
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'oreamnos_facebook_schedule',
      'Scheduled posts',
      channelDescription: 'Reminders shortly before a scheduled Page post',
      importance: Importance.high,
      priority: Priority.high,
      autoCancel: true,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
    );
    await _notificationsPlugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: const NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id: id);
  }

  /// Best-effort clipboard helper.
  Future<bool> copyToClipboard(String text) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (_) {
      return false;
    }
  }
}
