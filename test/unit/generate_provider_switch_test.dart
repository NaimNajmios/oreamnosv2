import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/ui/features/generate/views/generate_screen.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The quick provider switch now lives in the single "AI & options" sheet on
/// the Generate screen: the tile shows provider + effective model + tone, and
/// tapping it opens the sheet where Provider / Model / Advanced settings all
/// have one destination.
///
/// NOTE: uses bounded `pump()` calls instead of `pumpAndSettle()` because the
/// Generate screen owns animations that may never settle in tests.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> setUp() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const storage = FlutterSecureStorage();
    final prefService = PreferencesService(
      prefs: prefs,
      secureStorage: storage,
    );
    await prefService.setSelectedModel(AiProvider.gemini, 'gemini-2.0-flash');

    await getIt.reset();
    await configureDependencies();
    getIt.allowReassignment = true;
    getIt.registerLazySingleton<PreferencesService>(() => prefService);
    getIt.registerLazySingleton<UsageService>(() => UsageService(prefs));
    getIt.registerLazySingleton<LogService>(() => LogService(prefs));

    final container = ProviderContainer();
    container.read(settingsViewModelProvider);
    return container;
  }

  Future<void> pumpGenerate(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: GenerateScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> openOptionsSheet(WidgetTester tester) async {
    await tester.tap(find.text('Gemini • gemini-2.0-flash • Formal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('AI & options'), findsOneWidget);
  }

  group('Generate AI & options sheet', () {
    testWidgets('tile shows provider + model; sheet opens provider picker', (
      tester,
    ) async {
      final container = await setUp();
      addTearDown(container.dispose);
      await pumpGenerate(tester, container);

      expect(tester.takeException(), isNull);
      expect(find.text('Gemini • gemini-2.0-flash • Formal'), findsOneWidget);

      await openOptionsSheet(tester);
      await tester.tap(find.text('Provider'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Select AI Provider'), findsOneWidget);
      // The sheet is not the full Settings screen.
      expect(find.text('Active Provider'), findsNothing);
    });

    testWidgets('selecting Groq updates the tile and settings state', (
      tester,
    ) async {
      final container = await setUp();
      addTearDown(container.dispose);
      await pumpGenerate(tester, container);

      await openOptionsSheet(tester);
      await tester.tap(find.text('Provider'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('Groq'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Select AI Provider'), findsNothing);
      expect(
        container.read(settingsViewModelProvider).selectedProvider,
        AiProvider.groq,
      );

      // Close the sheet so the Compose tile is visible again. The sheet is
      // scrollable, so bring Done into view on short test surfaces first.
      await tester.scrollUntilVisible(
        find.text('Done'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pump();
      await tester.tap(find.text('Done'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.text('Groq • ${AiProvider.groq.defaultModelId} • Formal'),
        findsOneWidget,
      );
    });

    testWidgets('sheet exposes Model, generation options and Settings', (
      tester,
    ) async {
      final container = await setUp();
      addTearDown(container.dispose);
      await pumpGenerate(tester, container);

      // The old separate tune icon is gone — everything is in the one sheet.
      expect(
        find.byWidgetPredicate(
          (w) => w is IconButton && w.tooltip == 'Model & Settings',
        ),
        findsNothing,
      );

      await openOptionsSheet(tester);
      expect(find.text('Model'), findsOneWidget);
      expect(find.text('Advanced settings'), findsOneWidget);
      expect(find.text('Convert UK times'), findsOneWidget);
      expect(find.text('Keep Structure'), findsOneWidget);
    });
  });
}
