import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/card_template.dart';

/// The 16 pre-minimization templates and the survivor that absorbed each
/// (docs/card-minimization-decisions.md). Both spellings must resolve:
/// snake_case intents and camelCase enum names.
const _legacy = <(String, String, CardTemplate)>[
  ('social_post', 'socialPost', CardTemplate.breakingNews),
  ('rivalry', 'rivalry', CardTemplate.matchStatsComparison),
  ('contract_expiry', 'contractExpiry', CardTemplate.transferNews),
  ('award_nominee', 'awardNominee', CardTemplate.topStats),
  ('goal', 'goal', CardTemplate.detailedScoreboard),
  ('full_time', 'fullTime', CardTemplate.detailedScoreboard),
  ('next_up', 'nextUp', CardTemplate.matchPreview),
  ('substitution', 'substitution', CardTemplate.detailedScoreboard),
  ('kit_reveal', 'kitReveal', CardTemplate.transferNews),
  ('signing', 'signing', CardTemplate.transferNews),
  ('birthday', 'birthday', CardTemplate.onThisDay),
  ('milestone', 'milestone', CardTemplate.onThisDay),
  ('player_of_the_match', 'playerOfTheMatch', CardTemplate.playerSpotlight),
  ('profile_qa', 'profileQA', CardTemplate.headlineQuote),
  ('season_review', 'seasonReview', CardTemplate.topStats),
  ('stats_dashboard', 'statsDashboard', CardTemplate.topStats),
];

void main() {
  group('CardTemplate.absorb legacy names', () {
    for (final (snake, camel, survivor) in _legacy) {
      test('$snake / $camel -> ${survivor.name}', () {
        expect(CardTemplate.absorb(snake), survivor);
        expect(CardTemplate.absorb(camel), survivor);
        // Back-compat wrappers resolve identically.
        expect(CardTemplate.fromIntent(snake), survivor);
        expect(CardTemplate.fromLegacy(camel), survivor);
        expect(CardTemplate.isKnownIntent(snake), isTrue);
        expect(CardTemplate.isKnownIntent(camel), isTrue);
      });
    }
  });

  group('CardTemplate.absorb survivors', () {
    for (final t in CardTemplate.all) {
      test('${t.templateIntent} / ${t.name} -> ${t.name}', () {
        expect(CardTemplate.absorb(t.templateIntent), t);
        expect(CardTemplate.absorb(t.name), t);
        expect(CardTemplate.isKnownIntent(t.templateIntent), isTrue);
      });
    }

    test('injuryReport is a survivor, not a legacy fallback', () {
      expect(CardTemplate.absorb('injury_report'), CardTemplate.injuryReport);
      expect(CardTemplate.absorb('injuryReport'), CardTemplate.injuryReport);
    });
  });

  group('CardTemplate.absorb unknown input', () {
    test('unknown, blank and null fall back to breakingNews, never throw', () {
      expect(
        CardTemplate.absorb('nonexistent_template'),
        CardTemplate.breakingNews,
      );
      expect(CardTemplate.absorb(''), CardTemplate.breakingNews);
      expect(CardTemplate.absorb('   '), CardTemplate.breakingNews);
      expect(CardTemplate.absorb(null), CardTemplate.breakingNews);
      expect(CardTemplate.fromIntent(null), CardTemplate.breakingNews);
      expect(CardTemplate.fromLegacy('nope'), CardTemplate.breakingNews);
      expect(CardTemplate.isKnownIntent('nonexistent_template'), isFalse);
    });

    test('surrounding whitespace is trimmed', () {
      expect(CardTemplate.absorb('  goal  '), CardTemplate.detailedScoreboard);
      expect(
        CardTemplate.absorb(' playerSpotlight '),
        CardTemplate.playerSpotlight,
      );
    });
  });
}
