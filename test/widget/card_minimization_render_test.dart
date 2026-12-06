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
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/renderers/card_canvas_dispatcher.dart';

import '../helpers/test_helpers.dart';

/// Phase 5 verification for template minimization
/// (docs/card-minimization-decisions.md): every surviving template renders at
/// all 5 export ratios with full, sparse (required-only) and max-length data
/// without overflow exceptions.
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

  final longText = ('word ' * 18).trim(); // ~90 chars
  final longName = ('Panjang Sekali ' * 3).trim();
  // Cap-realistic lengths (registry maxChars per field).
  final long60 = longText.substring(0, 60);
  final long40 = longText.substring(0, 40);
  final name25 = longName.substring(0, 25);
  final team20 = longName.substring(0, 20);

  List<LineupPlayer> starters(int n, {String namePrefix = 'Player'}) => [
    for (var i = 1; i <= n; i++)
      LineupPlayer(number: '$i', name: '$namePrefix $i'),
  ];

  final cases = <CardTemplate, List<({String label, CardData data})>>{
    CardTemplate.playerSpotlight: [
      (
        label: 'full',
        data: const CardData.playerSpotlight(
          playerName: 'Haaland',
          club: 'City',
          goals: 3,
          assists: 1,
          keyQuote: 'Hat-trick heroics at the Etihad',
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.playerSpotlight(playerName: 'A', club: 'B'),
      ),
      (
        label: 'long',
        data: CardData.playerSpotlight(
          playerName: name25,
          club: team20,
          goals: 12,
          assists: 5,
          keyQuote: longText,
        ),
      ),
    ],
    CardTemplate.headlineQuote: [
      (
        label: 'full',
        data: const CardData.headlineQuote(
          headline: 'Pep on the title race',
          subtext: 'We take it one match at a time and believe.',
          quoteAuthor: 'Pep Guardiola',
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.headlineQuote(
          headline: 'H',
          subtext: 'S',
          quoteAuthor: 'A',
        ),
      ),
      (
        label: 'long',
        data: CardData.headlineQuote(
          headline: long60,
          subtext: longText,
          quoteAuthor: name25,
        ),
      ),
    ],
    CardTemplate.topStats: [
      (
        label: 'full',
        data: const CardData.topStats(
          stats: [
            StatItem(label: 'Goals', value: '27'),
            StatItem(label: 'Assists', value: '9'),
            StatItem(label: 'Apps', value: '31'),
          ],
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.topStats(
          stats: [StatItem(label: 'G', value: '2')],
        ),
      ),
      (
        label: 'long',
        data: CardData.topStats(
          stats: [
            StatItem(label: long40, value: '1234567890'),
            StatItem(label: longName, value: '123456789'),
          ],
        ),
      ),
    ],
    CardTemplate.transferNews: [
      (
        label: 'full',
        data: const CardData.transferNews(
          playerName: 'Bellingham',
          action: 'SAH',
          fromTeam: 'Dortmund',
          toTeam: 'Real Madrid',
          fee: 'RM450J',
          contractLength: '6 tahun',
          transferType: 'Tetap',
          feeCategory: 'Pasaran',
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.transferNews(
          playerName: 'P',
          fromTeam: 'A',
          toTeam: 'B',
        ),
      ),
      (
        label: 'long',
        data: CardData.transferNews(
          playerName: name25,
          action: 'SAH',
          fromTeam: team20,
          toTeam: team20,
          fee: 'RM450,000',
          contractLength: '5 tahun (2031)',
        ),
      ),
    ],
    CardTemplate.breakingNews: [
      (
        label: 'full',
        data: const CardData.breakingNews(
          headline: 'Signing announced at midnight',
          subtext: 'The club confirmed the deal in a short statement.',
          name: 'JDT',
          handle: '@jdt',
          metrics: '1.2M views',
        ),
      ),
      (label: 'sparse', data: const CardData.breakingNews(headline: 'H')),
      (
        label: 'long',
        data: CardData.breakingNews(
          headline: long60,
          subtext: longText,
          name: 'Persatuan Bolasepak',
          handle: '@persatuanbolasepak',
          metrics: '1.2M views • 45K likes',
        ),
      ),
    ],
    CardTemplate.matchPreview: [
      (
        label: 'full',
        data: const CardData.matchPreview(
          competition: 'Malaysia Super League',
          homeTeam: 'JDT',
          awayTeam: 'Selangor',
          kickoffTime: '9:00 PM',
          matchTime: '9:00 PM',
          stadium: 'Stadium Sultan Ibrahim',
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.matchPreview(homeTeam: 'A', awayTeam: 'B'),
      ),
      (
        label: 'long',
        data: CardData.matchPreview(
          competition: 'Malaysia Super League',
          homeTeam: 'Pasukan Panjang FC',
          awayTeam: 'Pasukan Panjang FC',
          kickoffTime: '9:00 PM 12 Mei',
          matchTime: '9:00 PM 12 Mei',
          stadium: 'Stadium Sultan Ibrahim',
        ),
      ),
    ],
    CardTemplate.detailedScoreboard: [
      (
        label: 'full',
        data: const CardData.detailedScoreboard(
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
          penaltyShootout: 'JDT win 4-2 on pens',
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.detailedScoreboard(homeTeam: 'A', awayTeam: 'B'),
      ),
      (
        label: 'long',
        data: CardData.detailedScoreboard(
          homeTeam: team20,
          awayTeam: team20,
          homeScore: 12,
          awayScore: 10,
          homeScorers: long60,
          awayScorers: long60,
          possession: '48 - 52',
          shotsOnTarget: '20 - 18',
          competition: longName.substring(0, 25),
          matchStatus: 'FULL TIME',
          penaltyShootout: longText,
        ),
      ),
    ],
    CardTemplate.onThisDay: [
      (
        label: 'full',
        data: const CardData.onThisDay(headline: 'Historic win', yearsAgo: 10),
      ),
      (label: 'sparse', data: const CardData.onThisDay(headline: 'H')),
      (label: 'long', data: CardData.onThisDay(headline: long60, yearsAgo: 25)),
    ],
    CardTemplate.startingXI: [
      (
        label: 'full',
        data: CardData.startingXI(
          teamName: 'JDT',
          formation: '4-3-3',
          manager: 'Coach X',
          starters: starters(11),
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.startingXI(
          teamName: 'T',
          formation: '4-3-3',
          starters: [LineupPlayer(number: '1', name: 'A')],
        ),
      ),
      (
        label: 'long',
        data: CardData.startingXI(
          teamName: team20,
          formation: '3-4-2-1',
          manager: name25,
          starters: starters(11, namePrefix: longName),
        ),
      ),
    ],
    CardTemplate.matchStatsComparison: [
      (
        label: 'full',
        data: const CardData.matchStatsComparison(
          stats: [
            ComparisonStat(
              label: 'Possession',
              homeValue: '55%',
              awayValue: '45%',
            ),
            ComparisonStat(label: 'Shots', homeValue: '14', awayValue: '9'),
            ComparisonStat(label: 'Corners', homeValue: '5', awayValue: '3'),
          ],
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.matchStatsComparison(
          stats: [
            ComparisonStat(label: 'Poss', homeValue: '55%', awayValue: '45%'),
          ],
        ),
      ),
      (
        label: 'long',
        data: CardData.matchStatsComparison(
          stats: [
            ComparisonStat(
              label: long40,
              homeValue: '1234567890',
              awayValue: '1234567890',
            ),
            ComparisonStat(
              label: longName,
              homeValue: '123456',
              awayValue: '654321',
            ),
          ],
        ),
      ),
    ],
    CardTemplate.tableStandings: [
      (
        label: 'full',
        data: CardData.tableStandings(
          leagueName: 'Malaysia Super League',
          matchday: 'Perlawanan 28',
          highlightedTeam: 'JDT',
          standings: [
            for (var i = 1; i <= 12; i++)
              TableRow(
                position: i,
                teamName: 'Team $i',
                played: 28,
                won: 20,
                drawn: 5,
                lost: 3,
                points: 65 - i,
              ),
          ],
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.tableStandings(
          leagueName: 'EPL',
          standings: [
            TableRow(
              position: 1,
              teamName: 'City',
              played: 10,
              won: 7,
              drawn: 2,
              lost: 1,
              points: 23,
            ),
          ],
        ),
      ),
      (
        label: 'long',
        data: CardData.tableStandings(
          leagueName: 'Liga Super Malaysia 2026',
          matchday: 'Perlawanan 28',
          highlightedTeam: 'Pasukan Panjang Sekali FC',
          standings: [
            for (var i = 1; i <= 12; i++)
              TableRow(
                position: i,
                teamName: 'Pasukan Panjang Sekali FC',
                played: 28,
                won: 20,
                drawn: 5,
                lost: 3,
                points: 65 - i,
              ),
          ],
        ),
      ),
    ],
    CardTemplate.injuryReport: [
      (
        label: 'full',
        data: const CardData.injuryReport(
          teamName: 'JDT',
          injuries: [
            InjuryItem(playerName: 'Arif', injury: 'ACL tear', status: 'Out'),
            InjuryItem(
              playerName: 'Bergson',
              injury: 'Hamstring',
              status: 'Out',
            ),
            InjuryItem(
              playerName: 'Fadhli',
              injury: 'Knock',
              status: 'Doubtful',
            ),
          ],
        ),
      ),
      (
        label: 'sparse',
        data: const CardData.injuryReport(
          teamName: 'T',
          injuries: [InjuryItem(playerName: 'A', injury: 'ACL', status: 'Out')],
        ),
      ),
      (
        label: 'long',
        data: CardData.injuryReport(
          teamName: team20,
          injuries: [
            for (var i = 1; i <= 6; i++)
              InjuryItem(playerName: longName, injury: longText, status: 'Out'),
          ],
        ),
      ),
    ],
    CardTemplate.freeform: [
      (
        label: 'full',
        data: const CardData.sparse(
          headline: 'Custom headline',
          subtext: 'Custom body text goes here',
          microStat: 'EST 2026',
        ),
      ),
      (label: 'sparse', data: const CardData.sparse(headline: 'H')),
      (
        label: 'long',
        data: CardData.sparse(
          headline: long60,
          subtext: longText,
          microStat: longText.substring(0, 24),
        ),
      ),
    ],
  };

  for (final entry in cases.entries) {
    final template = entry.key;
    testWidgets('renders $template at all ratios (full/sparse/long)', (
      tester,
    ) async {
      for (final size in ExportSize.values) {
        for (final testCase in entry.value) {
          final width = 360.0;
          final height = width * size.height / size.width;
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                home: Scaffold(
                  body: SizedBox(
                    width: width,
                    height: height,
                    child: CardCanvasDispatcher(
                      cardData: testCase.data,
                      config: CardConfig(
                        template: template,
                        exportSize: size,
                        colorPair: const [Colors.blue, Colors.purple],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          final exception = tester.takeException();
          expect(
            exception,
            isNull,
            reason: '$template ${size.name} ${testCase.label}: $exception',
          );
        }
      }
    });
  }
}
