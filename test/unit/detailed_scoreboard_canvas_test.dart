import 'package:flutter/material.dart' hide CardTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/card_data_extractor.dart';
import 'package:oreamnos/data/services/export_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/primitives/split_bar.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/renderers/detailed_scoreboard_canvas.dart';

import '../helpers/test_helpers.dart';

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

  const fullData = CardData.detailedScoreboard(
    homeTeam: 'JDT',
    awayTeam: 'Pahang',
    homeScore: 2,
    awayScore: 1,
    homeScorers: "Arif 12', Bergson 57'",
    awayScorers: "Fadhli 80'",
    possession: '62%',
    shotsOnTarget: '14 - 9',
    competition: 'Malaysia Super League',
    matchStatus: 'FT',
    corners: '5 - 3',
    fouls: '11 - 13',
    attendance: '34,211',
  );

  Future<void> pumpScoreboard(
    WidgetTester tester, {
    required CardData data,
    required Size size,
    CardConfig config = const CardConfig(
      brandHandle: '@tracefc',
      colorPair: [Color(0xFF1A237E), Color(0xFF0D47A1)],
    ),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: size.width,
              height: size.height,
              child: DetailedScoreboardCanvas(
                data: data as DetailedScoreboard,
                config: config,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('portrait: hero + capped stats + chrome footer', (tester) async {
    await pumpScoreboard(tester, data: fullData, size: const Size(380, 475));

    expect(tester.takeException(), isNull);
    expect(find.text('2 – 1'), findsOneWidget);
    expect(find.text('62% – 38%'), findsOneWidget);
    expect(find.text('14 – 9'), findsOneWidget);
    // Corners/fouls rows were removed in template minimization, even though
    // the data still carries them; only possession + shots bars render.
    expect(find.text('5 – 3'), findsNothing);
    expect(find.text('11 – 13'), findsNothing);
    expect(find.byType(SplitStatRow), findsNWidgets(2));
    // Footer: attendance slot removed; configured handle right (never brand).
    expect(find.text('Att 34,211'), findsNothing);
    expect(find.text('@tracefc'), findsOneWidget);
  });

  testWidgets('all-N/A data renders kicker only, no bars, no overflow', (
    tester,
  ) async {
    await pumpScoreboard(
      tester,
      data: const CardData.detailedScoreboard(homeTeam: 'A', awayTeam: 'B'),
      size: const Size(380, 475),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('MATCH RESULT'), findsOneWidget);
    expect(find.byType(SplitStatRow), findsNothing);
  });

  testWidgets('wide layout fits 16:9 with long team names', (tester) async {
    await pumpScoreboard(
      tester,
      data: const CardData.detailedScoreboard(
        homeTeam: 'Johor Darul Taqzim',
        awayTeam: 'Sri Pahang Football Club',
        homeScore: 12,
        awayScore: 10,
        possession: '48 - 52',
        shotsOnTarget: '20 - 18',
        corners: '9 - 7',
        competition: 'Malaysia Super League',
      ),
      size: const Size(380, 214),
      config: const CardConfig(exportSize: ExportSize.wide),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('12 – 10'), findsOneWidget);
    // Wide caps to the single highest-priority bar.
    expect(find.byType(SplitStatRow), findsOneWidget);
  });

  testWidgets('story layout fits 9:16', (tester) async {
    await pumpScoreboard(
      tester,
      data: fullData,
      size: const Size(380, 675),
      config: const CardConfig(exportSize: ExportSize.story),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('2 – 1'), findsOneWidget);
  });
}
