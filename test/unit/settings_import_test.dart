import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/models/app_theme_mode.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';
import 'package:oreamnos/ui/features/settings/views/settings_backup_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PreferencesService prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final rawPrefs = await SharedPreferences.getInstance();
    prefs = PreferencesService(
      prefs: rawPrefs,
      secureStorage: const FlutterSecureStorage(),
    );
    await getIt.reset();
    getIt.allowReassignment = true;
    getIt.registerLazySingleton<PreferencesService>(() => prefs);
    getIt.registerLazySingleton<UsageService>(() => UsageService(rawPrefs));
    getIt.registerLazySingleton<LogService>(() => LogService(rawPrefs));
  });

  tearDown(() async {
    await getIt.reset();
  });

  Future<ProviderContainer> waitForLoad() async {
    final container = ProviderContainer();
    container.read(settingsViewModelProvider);
    for (var i = 0; i < 100; i++) {
      // ignore: avoid_manual_providers_as_generated_provider_dependency
      if (container.read(settingsViewModelProvider).isInitialized) {
        return container;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw StateError('Settings state never initialized');
  }

  test('import persists values and refresh syncs the visible state', () async {
    await prefs.setThemeMode(AppThemeMode.light);
    await prefs.setReadingTextSize(14);
    final container = await waitForLoad();
    final notifier = container.read(settingsViewModelProvider.notifier);
    expect(
      container.read(settingsViewModelProvider).themeMode,
      AppThemeMode.light,
    );

    final backup = parseSettingsBackup(
      jsonEncode({
        AppConstants.keyThemeMode: AppThemeMode.dark.name,
        AppConstants.keyReadingTextSize: 20.0,
        AppConstants.keyToneMode: 'casual',
      }),
    );
    await notifier.importSettings(backup);

    // Import writes preferences directly; state stays stale until refresh.
    expect(
      container.read(settingsViewModelProvider).themeMode,
      AppThemeMode.light,
    );

    await notifier.refresh();
    final state = container.read(settingsViewModelProvider);
    expect(state.themeMode, AppThemeMode.dark);
    expect(state.readingTextSize, 20.0);
    expect(state.toneMode, 'casual');

    container.dispose();
  });
}
