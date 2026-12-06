import 'package:flutter/material.dart' hide TableRow;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/card_data_extractor.dart';
import 'package:oreamnos/data/services/export_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/renderers/card_canvas_dispatcher.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/renderers/detailed_scoreboard_canvas.dart';

import '../helpers/test_helpers.dart';

/// Absorption wiring checks from docs/card-minimization-decisions.md Phase 4
/// Batch 3: merged templates render their absorbed data on survivors.
void main() {
  setUpAll(() async {
    final prefs = await createMockPrefs();
    final prefService = createTestPreferencesService(prefs);
    await getIt.reset();
    getIt.registerLazySingleton<PreferencesService>(() => prefService);
    getIt.registerLazySingleton<UsageService>(
      () => createTestUsageService(prefs),
    );
    getIt.registerLazySingleton<ExportService>(() => ExportService());
    getIt.registerLazySingleton<CardDataExtractor>(() => CardDataExtractor());
  });

  final config = CardConfig(colorPair: [Colors.blue, Colors.purple]);

  Future<void> pumpCard(WidgetTester tester, CardData data) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 480,
              child: CardCanvasDispatcher(cardData: data, config: config),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('transferNews renders fee hero with player name', (tester) async {
    await pumpCard(
      tester,
      const CardData.transferNews(
        playerName: 'Bellingham',
        action: 'SAH',
        fromTeam: 'Dortmund',
        toTeam: 'Real',
        fee: 'RM10J',
      ),
    );
    expect(find.textContaining('RM10J'), findsWidgets);
    expect(find.textContaining('Bellingham'), findsWidgets);
    expect(find.textContaining('Dortmund'), findsWidgets);
  });

  testWidgets('playerSpotlight renders revived keyQuote line', (tester) async {
    await pumpCard(
      tester,
      const CardData.playerSpotlight(
        playerName: 'Salah',
        club: 'Liverpool',
        goals: 3,
        assists: 1,
        keyQuote: 'Calon pemain terbaik perlawanan',
        rating: 9.0,
        position: 'Winger',
      ),
    );
    expect(find.textContaining('Calon pemain terbaik'), findsWidgets);
    // Removed elements stay removed even when the data carries them.
    expect(find.textContaining('Winger'), findsNothing);
    expect(find.textContaining('9.0'), findsNothing);
  });

  testWidgets('breakingNews renders social identity line and metrics', (
    tester,
  ) async {
    await pumpCard(
      tester,
      const CardData.breakingNews(
        headline: 'Big signing announced',
        subtext: 'Details here',
        name: 'JDT',
        handle: '@jdt',
        metrics: '1.2M views',
      ),
    );
    expect(find.textContaining('@jdt'), findsWidgets);
    expect(find.textContaining('1.2M views'), findsWidgets);
    expect(find.textContaining('BREAKING'), findsNothing);
  });

  testWidgets('detailedScoreboard renders absorbed goal scorers', (
    tester,
  ) async {
    await pumpCard(
      tester,
      const CardData.detailedScoreboard(
        homeTeam: 'JDT',
        awayTeam: 'Pahang',
        homeScore: 2,
        awayScore: 1,
        homeScorers: "Arif 12'",
      ),
    );
    expect(find.textContaining("Arif 12'"), findsWidgets);
    // Corners/fouls bars are gone even if the data carries them.
    expect(find.textContaining('Corners'), findsNothing);
  });

  testWidgets('legacy moment goal JSON renders as detailedScoreboard', (
    tester,
  ) async {
    final legacy = CardData.fromJson({
      'runtimeType': 'moment',
      'headline': 'GOAL',
      'score': '2 - 1',
      'playerName': 'Arif',
      'suggestedTemplate': 'goal',
    });
    await pumpCard(tester, legacy);
    expect(find.byType(DetailedScoreboardCanvas), findsOneWidget);
    expect(find.textContaining('Arif'), findsWidgets);
  });
}
