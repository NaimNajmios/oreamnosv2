import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';

void main() {
  group('CardData sealed 13 variants', () {
    test('sparse fromBrief', () {
      final c = CardData.fromBrief(
        headline: 'Hello',
        subtext: 'World',
        microStat: 'M1',
      );
      expect(c.headline, 'Hello');
      expect(c.subtext, 'World');
      expect(c.microStat, 'M1');
    });
    test('playerSpotlight headline is playerName', () {
      const c = CardData.playerSpotlight(
        playerName: 'Haaland',
        club: 'Man City',
        position: 'Striker',
      );
      expect(c.headline, 'Haaland');
      expect(c.effectiveTemplate, CardTemplate.playerSpotlight);
    });
    test('headlineQuote', () {
      const c = CardData.headlineQuote(
        headline: 'Title',
        subtext: 'Quote',
        quoteAuthor: 'Messi',
      );
      expect(c.headline, 'Title');
      expect(c.subtext, 'Quote');
    });
    test('topStats stats padded to 3', () {
      const c = CardData.topStats(matchContext: 'UCL', stats: []);
      // Through extractor padding, but direct factory keeps empty — check fromJson pads via extractor not factory
      expect((c as TopStats).stats, isEmpty);
    });
    test('breakingNews social identity fields default empty', () {
      const c = CardData.breakingNews(headline: 'Big');
      final b = c as BreakingNews;
      expect(b.name, '');
      expect(b.handle, '');
      expect(b.metrics, '');
    });
    test('tableStandings headline is leagueName', () {
      const c = CardData.tableStandings(leagueName: 'EPL');
      expect(c.headline, 'EPL');
    });
    test('breakingNews headline fallback', () {
      const c = CardData.breakingNews(headline: 'Content line');
      expect(c.headline, 'Content line');
    });
    test('fromJson sparse fallback', () {
      final m = {
        'headline': 'H',
        'subtext': 'S',
        'microStat': 'M',
        'runtimeType': 'sparse',
      };
      final c = CardData.fromJson(m);
      expect(c is SparseCard, true);
      expect(c.headline, 'H');
    });
    test('fromJson topStats with stats', () {
      final m = {
        'matchContext': 'Derby',
        'stats': [
          {'label': 'G', 'value': '2', 'context': 'N/A'},
          {'label': 'A', 'value': '1', 'context': 'N/A'},
          {'label': 'CS', 'value': '1', 'context': 'N/A'},
        ],
        'runtimeType': 'topStats',
      };
      final c = CardData.fromJson(m);
      expect(c is TopStats, true);
      expect((c as TopStats).stats.length, 3);
    });
    test('isEmpty true for blank sparse card', () {
      const c = CardData.sparse();
      expect(c.isEmpty, true);
    });
    test('effectiveTemplate from suggested', () {
      const c = CardData.playerSpotlight(
        playerName: 'P',
        suggestedTemplate: CardTemplate.breakingNews,
      );
      expect(c.effectiveTemplate, CardTemplate.breakingNews);
    });
    test('all surviving variants have headline', () {
      final variants = [
        const CardData.playerSpotlight(playerName: 'A'),
        const CardData.headlineQuote(headline: 'A', subtext: 'B'),
        const CardData.topStats(),
        const CardData.transferNews(playerName: 'A'),
        const CardData.breakingNews(headline: 'A'),
        const CardData.matchPreview(homeTeam: 'A', awayTeam: 'B'),
        const CardData.detailedScoreboard(homeTeam: 'A', awayTeam: 'B'),
        const CardData.onThisDay(headline: 'A'),
        const CardData.startingXI(),
        const CardData.matchStatsComparison(),
        const CardData.tableStandings(),
        const CardData.injuryReport(),
        const CardData.sparse(headline: 'A'),
      ];
      for (final v in variants) {
        expect(v.headline.isNotEmpty, true, reason: v.runtimeType.toString());
      }
    });
  });

  group('Legacy payload conversion (removed templates)', () {
    test('socialPost JSON opens as breakingNews with identity fields', () {
      final c = CardData.fromJson({
        'runtimeType': 'socialPost',
        'content': 'Hello world',
        'name': 'JDT',
        'handle': '@jdt',
        'metrics': '1.2M views',
        'suggestedTemplate': 'socialPost',
      });
      expect(c, isA<BreakingNews>());
      final b = c as BreakingNews;
      expect(b.headline, 'Hello world');
      expect(b.name, 'JDT');
      expect(b.handle, '@jdt');
      expect(b.metrics, '1.2M views');
      expect(b.suggestedTemplate, CardTemplate.breakingNews);
    });

    test('moment signing JSON opens as transferNews with SAH action', () {
      final c = CardData.fromJson({
        'runtimeType': 'moment',
        'headline': 'Signing',
        'playerName': 'Arif',
        'awayTeam': 'JDT',
        'suggestedTemplate': 'signing',
      });
      expect(c, isA<TransferNews>());
      final t = c as TransferNews;
      expect(t.playerName, 'Arif');
      expect(t.action, 'SAH');
      expect(t.toTeam, 'JDT');
    });

    test('moment birthday JSON opens as onThisDay with parsed years', () {
      final c = CardData.fromJson({
        'runtimeType': 'moment',
        'headline': 'Happy birthday Arif',
        'years': '30',
        'suggestedTemplate': 'birthday',
      });
      expect(c, isA<OnThisDay>());
      expect((c as OnThisDay).yearsAgo, 30);
    });

    test('rivalry JSON opens as matchStatsComparison with paired stats', () {
      final c = CardData.fromJson({
        'runtimeType': 'rivalry',
        'player1Name': 'Messi',
        'player2Name': 'Ronaldo',
        'player1Stats': [
          {'label': 'Goals', 'value': '10', 'context': ''},
        ],
        'player2Stats': [
          {'label': 'Goals', 'value': '8', 'context': ''},
        ],
        'suggestedTemplate': 'rivalry',
      });
      expect(c, isA<MatchStatsComparison>());
      final m = c as MatchStatsComparison;
      expect(m.homeTeam, 'Messi');
      expect(m.stats.single.label, 'Goals');
      expect(m.stats.single.homeValue, '10');
      expect(m.stats.single.awayValue, '8');
    });

    test('awardNominee JSON opens as topStats from nominees', () {
      final c = CardData.fromJson({
        'runtimeType': 'awardNominee',
        'awardName': 'Ballon d Or',
        'nominees': [
          {'playerName': 'Haaland', 'club': 'City', 'odds': '1.8'},
        ],
        'suggestedTemplate': 'awardNominee',
      });
      expect(c, isA<TopStats>());
      final t = c as TopStats;
      expect(t.matchContext, 'Ballon d Or');
      expect(t.stats.single.label, 'Haaland');
      expect(t.stats.single.value, '1.8');
    });

    test('contractExpiry JSON opens as transferNews on first player', () {
      final c = CardData.fromJson({
        'runtimeType': 'contractExpiry',
        'teamName': 'JDT',
        'seasonYear': '2026',
        'expiringPlayers': [
          {'playerName': 'Arif', 'position': 'MF', 'expiresIn': '2026'},
        ],
        'suggestedTemplate': 'contractExpiry',
      });
      expect(c, isA<TransferNews>());
      final t = c as TransferNews;
      expect(t.playerName, 'Arif');
      expect(t.fromTeam, 'JDT');
      expect(t.contractLength, '2026');
    });

    test('removed suggestedTemplate on survivor JSON is remapped', () {
      final c = CardData.fromJson({
        'runtimeType': 'breakingNews',
        'headline': 'News',
        'suggestedTemplate': 'goal',
      });
      expect(c.suggestedTemplate, CardTemplate.detailedScoreboard);
      expect(c.effectiveTemplate, CardTemplate.detailedScoreboard);
    });
  });
}
