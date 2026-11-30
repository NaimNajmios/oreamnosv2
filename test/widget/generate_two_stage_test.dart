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
    GenerateUiState state,
  ) async {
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
        child: const MaterialApp(home: GenerateScreen()),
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
}
