import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/ui/core/widgets/app_outlined_button.dart';
import 'package:oreamnos/ui/core/widgets/enhanced_loading_card.dart';
import 'package:oreamnos/ui/features/generate/widgets/generate_action_bar.dart';
import 'package:oreamnos/ui/features/generate/view_models/generate_state.dart';
import 'package:oreamnos/ui/features/generate/view_models/generate_view_model.dart';
import 'package:oreamnos/ui/features/generate/views/generate_screen.dart';

class _FakeGenerateViewModel extends GenerateViewModel {
  _FakeGenerateViewModel(this.initial);

  final GenerateUiState initial;

  @override
  GenerateUiState build() => initial;
}

const _post = CuratedPost(
  title: 'A headline',
  bodyMarkdown: 'Body copy that will be published.',
  hashtags: ['flutter', 'dart'],
  source: SourceAttribution(label: 'Example', url: 'https://example.com/story'),
  rawMarkdown: 'A headline\n\nBody copy that will be published.',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> pumpGenerate(
    WidgetTester tester,
    GenerateUiState state, {
    Size? surfaceSize,
    double textScale = 1,
  }) async {
    if (surfaceSize != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surfaceSize;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const storage = FlutterSecureStorage();
    await getIt.reset();
    await configureDependencies();
    getIt.allowReassignment = true;
    getIt.registerLazySingleton<PreferencesService>(
      () => PreferencesService(prefs: prefs, secureStorage: storage),
    );
    getIt.registerLazySingleton<UsageService>(() => UsageService(prefs));
    getIt.registerLazySingleton<LogService>(() => LogService(prefs));

    final container = ProviderContainer(
      overrides: [
        generateViewModelProvider.overrideWith(
          () => _FakeGenerateViewModel(state),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            );
          },
          home: const GenerateScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return container;
  }

  testWidgets('Compose idle has one Generate CTA and no result actions', (
    tester,
  ) async {
    await pumpGenerate(tester, const GenerateUiState());

    expect(tester.takeException(), isNull);
    expect(find.text('Generate Post'), findsOneWidget);
    expect(find.byType(GenerateActionBar), findsNothing);
    expect(find.textContaining('Try:'), findsNothing);
    expect(find.byTooltip('Card Studio'), findsNothing);
    expect(find.text('Refine'), findsNothing);
    expect(find.text('Output'), findsNothing);
  });

  testWidgets('generating shows one progress panel and a reachable Stop', (
    tester,
  ) async {
    await pumpGenerate(
      tester,
      const GenerateUiState(
        status: GenerateState.generating,
        generatingStep: GeneratingStep.prompting,
      ),
    );

    expect(find.byType(EnhancedLoadingCard), findsOneWidget);
    expect(find.widgetWithText(AppOutlinedButton, 'Stop'), findsOneWidget);
    expect(find.byType(GenerateActionBar), findsNothing);
    expect(find.text('Generate Post'), findsNothing);
  });

  testWidgets(
    'Result places refinement under the post with Apply on selection',
    (tester) async {
      final container = await pumpGenerate(
        tester,
        const GenerateUiState(curatedPost: _post),
      );

      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Card Studio'), findsOneWidget);
      expect(find.text('Refine'), findsOneWidget);
      expect(
        find.widgetWithText(AppOutlinedButton, 'Regenerate'),
        findsOneWidget,
      );
      expect(find.text('Regenerate from source'), findsNothing);
      expect(find.text('Included in copy'), findsOneWidget);
      expect(
        find.text('Review & publish'),
        findsNothing,
      ); // Page not connected.
      expect(find.text('Apply 1 refinement'), findsNothing);

      // Drive selection through the notifier: the pill gesture is covered by
      // refinement_pills_test.dart, and the small test surface obscures the
      // dock mid-transition.
      container
          .read(generateViewModelProvider.notifier)
          .togglePillSelection('default_rephrase');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Apply 1 refinement'), findsOneWidget);
    },
  );

  testWidgets('refining an existing post keeps Stop available', (tester) async {
    await pumpGenerate(
      tester,
      const GenerateUiState(
        curatedPost: _post,
        status: GenerateState.generating,
        generatingStep: GeneratingStep.prompting,
      ),
    );

    expect(find.widgetWithText(AppOutlinedButton, 'Stop'), findsOneWidget);
    final regenerate = find.widgetWithText(AppOutlinedButton, 'Regenerate');
    expect(regenerate, findsOneWidget);
    expect(tester.widget<AppOutlinedButton>(regenerate).onPressed, isNull);
    expect(find.text('New Entry'), findsNothing);
  });

  // The Paste / Scan image / Clear pills must stay on one horizontal line
  // once text is pasted (no wrap to a second line, no horizontal scroll);
  // the word/char counter moves below them instead of squeezing them.
  for (final (width, scale) in [(360.0, 1.0), (320.0, 1.0), (360.0, 2.0)]) {
    testWidgets('pasted text keeps pills on one line at ${width.toInt()}dp'
        '${scale == 1 ? '' : ' / ${scale}x text'}, counter below', (
      tester,
    ) async {
      await pumpGenerate(
        tester,
        const GenerateUiState(),
        surfaceSize: Size(width, scale > 1 ? 1600 : 900),
        textScale: scale,
      );

      // Empty input: only Paste + Scan image, no Clear pill or counter.
      expect(find.text('Clear'), findsNothing);
      expect(find.textContaining('words •'), findsNothing);

      await tester.enterText(
        find.byType(TextField).first,
        'match report goes here',
      );
      //300ms+ lets the debounce timer fire so no timer is left pending.
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);
      expect(find.text('Paste'), findsOneWidget);
      expect(find.text('Scan image'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
      expect(find.text('4 words • 22 chars'), findsOneWidget);

      final pillY = tester.getCenter(find.text('Paste')).dy;
      expect(tester.getCenter(find.text('Scan image')).dy, closeTo(pillY, 0.1));
      expect(tester.getCenter(find.text('Clear')).dy, closeTo(pillY, 0.1));
      expect(
        tester.getCenter(find.text('4 words • 22 chars')).dy,
        greaterThan(pillY),
      );

      if (width == 360.0 && scale == 1.0) {
        // Screen readers announce all three pills as labelled buttons.
        final semanticsHandle = tester.ensureSemantics();
        expect(find.bySemanticsLabel('Paste'), findsOneWidget);
        expect(find.bySemanticsLabel('Scan image'), findsOneWidget);
        expect(find.bySemanticsLabel('Clear'), findsOneWidget);
        semanticsHandle.dispose();

        // The wider "Confirm?" state must not drop Clear to a second line.
        await tester.tap(find.text('Clear'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Confirm?'), findsOneWidget);
        expect(tester.getCenter(find.text('Confirm?')).dy, closeTo(pillY, 0.1));
        expect(tester.takeException(), isNull);
        // Let the 3s confirm timer expire so nothing is left pending.
        await tester.pump(const Duration(seconds: 3));
      }
    });
  }
}
