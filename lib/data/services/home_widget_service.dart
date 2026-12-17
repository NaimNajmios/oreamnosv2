import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:injectable/injectable.dart';

import 'package:oreamnos/domain/models/home_widget_snapshot.dart';

import 'log_service.dart';

/// Bridge between the Dart app state and the native home-screen widgets.
///
/// The widgets are Android-only for now: they render from a small string
/// payload written through `home_widget`, and every tap opens the app on a
/// go_router location. Widgets never act in the background, so secure-storage
/// tokens and the generation stack stay out of reach of a home-screen surface.
///
/// One payload feeds seven purpose-built widgets. Each has its own receiver, so
/// a push has to update every provider — a placed widget is bound to exactly
/// one component and would otherwise keep rendering whatever it last saw.
@lazySingleton
class HomeWidgetService {
  HomeWidgetService(this._log);

  final LogService _log;

  /// Must match the `<receiver android:name=".widget.*">` entries in
  /// AndroidManifest.xml.
  static const String nextUpProvider =
      'com.najmi.oreamnos.widget.OreamnosWidgetProvider';
  static const String quotaProvider =
      'com.najmi.oreamnos.widget.OreamnosQuotaWidgetProvider';
  static const String engagementProvider =
      'com.najmi.oreamnos.widget.OreamnosEngagementWidgetProvider';
  static const String draftsProvider =
      'com.najmi.oreamnos.widget.OreamnosDraftsWidgetProvider';
  static const String bestTimeProvider =
      'com.najmi.oreamnos.widget.OreamnosBestTimeWidgetProvider';
  static const String lastPostProvider =
      'com.najmi.oreamnos.widget.OreamnosLastPostWidgetProvider';
  static const String pageReachProvider =
      'com.najmi.oreamnos.widget.OreamnosPageReachWidgetProvider';

  /// Order matters only for the Settings picker.
  static const List<String> providers = [
    nextUpProvider,
    quotaProvider,
    engagementProvider,
    draftsProvider,
    bestTimeProvider,
    lastPostProvider,
    pageReachProvider,
  ];

  /// First failure per action logs at once; repeats inside this window are
  /// suppressed so a stuck channel cannot flood the log ring, while a failure
  /// that outlives it logs again. Keyed per action — each payload key, each
  /// provider — because a process-wide latch hid every failure after the
  /// first: silent-after-first is how a failed push reaches a home screen
  /// instead of a log.
  static const _warnWindow = Duration(minutes: 5);

  final _warnedAt = <String, DateTime>{};

  /// The widgets are Android-only; tests run on a desktop host where
  /// `Platform.isAndroid` is false, so they set this to drive `push()`.
  @visibleForTesting
  bool? debugPlatformOverride;

  bool get isSupported => debugPlatformOverride ?? Platform.isAndroid;

  /// Warm-start taps. Only listen on Android; other platforms have no plugin.
  Stream<Uri?> get clicks => HomeWidget.widgetClicked;

  /// Cold-start tap, if the launcher launched us from a widget.
  Future<Uri?> initialLaunchUri() async {
    if (!isSupported) return null;
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (error) {
      _warn('read initial widget launch', error);
      return null;
    }
  }

  /// Pushes [snapshot] to every widget and arms their next refreshes.
  ///
  /// Never throws: a widget write failing must not disturb the app, which is
  /// why the caller does not need to guard this call. Failures are isolated
  /// per key and per provider — one rejected key must not skip the remaining
  /// writes, and a write failing must not stop the receivers from being asked
  /// to re-render whatever did land. True only when every write succeeded.
  Future<bool> push(HomeWidgetSnapshot snapshot) async {
    if (!isSupported) return false;

    final Map<String, String> payload;
    try {
      payload = snapshot.toMap();
    } catch (error) {
      _warn('serialize snapshot', error);
      return false;
    }

    var complete = true;
    for (final entry in payload.entries) {
      try {
        await HomeWidget.saveWidgetData<String>(entry.key, entry.value);
      } catch (error) {
        complete = false;
        _warn('write payload key "${entry.key}"', error);
      }
    }

    for (final provider in providers) {
      try {
        await HomeWidget.updateWidget(qualifiedAndroidName: provider);
      } catch (error) {
        complete = false;
        _warn('update ${provider.split('.').last}', error);
      }
    }

    await _scheduleRefreshes(snapshot);
    return complete;
  }

  /// The payload is time-sensitive in three places: the next post going
  /// live, the Pacific quota reset, and the best-time slot's next occurrence
  /// passing. `updatePeriodMillis` (30 min) covers everything else,
  /// including the staleness footer.
  ///
  /// The plugin uses AlarmManager; without the exact-alarm permission these
  /// are inexact, which is fine for a countdown that still ticks locally.
  /// Scheduling is per provider because the plugin takes one receiver name.
  Future<void> _scheduleRefreshes(HomeWidgetSnapshot snapshot) async {
    final now = snapshot.updatedAt;
    final times = <DateTime>[
      if (snapshot.nextAt != null && snapshot.nextAt!.isAfter(now))
        snapshot.nextAt!.add(const Duration(minutes: 1)),
      if (snapshot.quotaResetAt != null && snapshot.quotaResetAt!.isAfter(now))
        snapshot.quotaResetAt!.add(const Duration(minutes: 1)),
      if (snapshot.bestSlotNextAt != null &&
          snapshot.bestSlotNextAt!.isAfter(now))
        snapshot.bestSlotNextAt!.add(const Duration(minutes: 1)),
    ];
    try {
      for (final provider in providers) {
        if (times.isEmpty) {
          await HomeWidget.cancelScheduledWidgetUpdates(
            qualifiedAndroidName: provider,
          );
        } else {
          await HomeWidget.scheduleWidgetUpdates(
            times,
            qualifiedAndroidName: provider,
          );
        }
      }
    } catch (error) {
      _warn('schedule widget refresh', error);
    }
  }

  void _warn(String action, Object error) {
    final now = DateTime.now();
    final last = _warnedAt[action];
    if (last != null && now.difference(last) < _warnWindow) return;
    _warnedAt[action] = now;
    _log.warning('Home widget $action failed: $error', tag: 'Widget');
  }
}
