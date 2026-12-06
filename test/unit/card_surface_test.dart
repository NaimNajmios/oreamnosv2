import 'package:flutter/material.dart' hide CardTheme;
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/config/theme/card_filters.dart';
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/primitives/form_dots.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/primitives/split_bar.dart';

void main() {
  group('CardTheme Broadcast Minimal tokens', () {
    test('surface steps and ink ramp match the token spec', () {
      expect(CardTheme.surface0, const Color(0xFF0B0E13));
      expect(CardTheme.surface1, const Color(0xFF12161E));
      expect(CardTheme.surface2, const Color(0xFF1A2029));
      expect(CardTheme.ink, const Color(0xFFF4F6F9));
      expect(CardTheme.ink60, const Color(0x99F4F6F9));
      expect(CardTheme.ink38, const Color(0x61F4F6F9));
      expect(CardTheme.hairline, const Color(0x14FFFFFF));
    });

    test('tile getters and status aliases resolve to existing tokens', () {
      final theme = CardTheme.from(colorPair: const [Color(0xFF1A237E)]);
      expect(theme.tile, CardTheme.surface1);
      expect(theme.tileStrong, CardTheme.surface2);
      expect(theme.positive, CardTheme.successColor);
      expect(theme.negative, CardTheme.alertColor);
    });
  });

  group('SurfaceMode migration', () {
    test('no image migrates to solid regardless of filter', () {
      expect(
        CardConfig.migrateSurfaceMode(
          hasImage: false,
          photoFilter: PhotoFilter.duotone,
        ),
        SurfaceMode.solid,
      );
    });

    test('duotone filter keeps duotone intent; other photos band', () {
      expect(
        CardConfig.migrateSurfaceMode(
          hasImage: true,
          photoFilter: PhotoFilter.duotone,
        ),
        SurfaceMode.duotone,
      );
      expect(
        CardConfig.migrateSurfaceMode(
          hasImage: true,
          photoFilter: PhotoFilter.blackWhite,
        ),
        SurfaceMode.photoBand,
      );
    });

    test('legacy image positions map onto band presets', () {
      expect(
        CardConfig.bandForImagePosition(ImagePosition.splitLeft),
        BandPosition.leftHalf,
      );
      expect(
        CardConfig.bandForImagePosition(ImagePosition.splitRight),
        BandPosition.rightHalf,
      );
      expect(
        CardConfig.bandForImagePosition(ImagePosition.background),
        BandPosition.topBand,
      );
    });

    test('scrim steps are discrete and legacy opacity maps onto them', () {
      expect(ScrimStep.soft.opacity, 0.35);
      expect(ScrimStep.medium.opacity, 0.55);
      expect(ScrimStep.strong.opacity, 0.75);
      expect(ScrimStep.fromLegacyOpacity(0.3), ScrimStep.soft);
      expect(ScrimStep.fromLegacyOpacity(0.55), ScrimStep.medium);
      expect(ScrimStep.fromLegacyOpacity(0.75), ScrimStep.strong);
    });

    test('CardConfig copyWith carries surface fields', () {
      const config = CardConfig();
      final copy = config.copyWith(
        surfaceMode: SurfaceMode.photoBand,
        scrimStep: ScrimStep.strong,
        duotoneStrength: DuotoneStrength.soft,
        bandPosition: BandPosition.bottomBand,
      );
      expect(copy.surfaceMode, SurfaceMode.photoBand);
      expect(copy.scrimStep, ScrimStep.strong);
      expect(copy.duotoneStrength, DuotoneStrength.soft);
      expect(copy.bandPosition, BandPosition.bottomBand);
    });
  });

  group('CardFilters duotone strength', () {
    test('strength 0 is grayscale, strength 1 is the full duotone', () {
      const shadow = Color(0xFF000000);
      const light = Color(0xFFFFFFFF);
      expect(
        CardFilters.duotoneWithStrength(shadow, light, 0),
        CardFilters.grayscale,
      );
      expect(
        CardFilters.duotoneWithStrength(shadow, light, 1),
        CardFilters.duotone(shadow, light),
      );
    });

    test('strength steps expose the documented factors', () {
      expect(DuotoneStrength.soft.factor, 0.5);
      expect(DuotoneStrength.medium.factor, 0.75);
      expect(DuotoneStrength.strong.factor, 1.0);
    });
  });

  group('SplitStatRow parsing', () {
    test('parses pairs, percents, and en-dash separators', () {
      expect(SplitStatRow.parsePair('14 - 9'), (home: 14.0, away: 9.0));
      expect(SplitStatRow.parsePair('5–3'), (home: 5.0, away: 3.0));
      expect(SplitStatRow.parseNumbers('62%'), [62.0]);
      expect(SplitStatRow.parsePair('N/A'), isNull);
      expect(SplitStatRow.parsePair('7'), isNull);
    });
  });

  group('FormDots parsing', () {
    test('extracts W/D/L only, case-insensitively', () {
      expect(FormDots.parse('WWl-D x w'), ['W', 'W', 'L', 'D', 'W']);
      expect(FormDots.parse(''), isEmpty);
    });
  });

  group('Legacy moment payload conversion', () {
    test('moment goal JSON converts to detailedScoreboard', () {
      final converted = CardData.fromJson({
        'runtimeType': 'moment',
        'headline': 'Goal',
        'score': '2 - 1',
        'playerName': 'Arif',
        'minute': "57'",
        'suggestedTemplate': 'goal',
      });
      expect(converted, isA<DetailedScoreboard>());
      final scoreboard = converted as DetailedScoreboard;
      expect(scoreboard.homeScore, 2);
      expect(scoreboard.awayScore, 1);
      expect(scoreboard.homeScorers, 'Arif');
      expect(scoreboard.suggestedTemplate, CardTemplate.detailedScoreboard);
    });
  });
}
