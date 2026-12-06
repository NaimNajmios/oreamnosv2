import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/services/auto_scrim.dart';

void main() {
  group('AutoScrim', () {
    test('bright palettes need a stronger scrim than dark ones', () {
      final bright = AutoScrim.opacityForPalette(const [Colors.white]);
      final dark = AutoScrim.opacityForPalette(const [Colors.black]);
      expect(bright, greaterThan(dark));
      expect(dark, AutoScrim.minOpacity);
    });

    test('opacity is clamped to the supported range', () {
      expect(
        AutoScrim.opacityForPalette(const [Colors.white, Colors.white]),
        lessThanOrEqualTo(AutoScrim.maxOpacity),
      );
    });

    test('requiredStep maps palette brightness to preset steps', () {
      expect(AutoScrim.requiredStep(const [Colors.white]), ScrimStep.strong);
      expect(AutoScrim.requiredStep(const [Colors.black]), ScrimStep.soft);
      expect(AutoScrim.requiredStep(null), ScrimStep.soft);
      expect(AutoScrim.requiredStep(const []), ScrimStep.soft);
      // Mid-bright palette lands in the middle step.
      final mid = AutoScrim.requiredStep(const [Color(0xFF808080)]);
      expect(mid, ScrimStep.medium);
    });

    test('averageColor averages palette channels', () {
      final avg = AutoScrim.averageColor(const [Colors.black, Colors.white]);
      expect((avg.r * 255).round(), closeTo(127, 1));
      expect((avg.g * 255).round(), closeTo(127, 1));
      expect((avg.b * 255).round(), closeTo(127, 1));
      expect(AutoScrim.averageColor(const []), const Color(0xFF0B0E13));
    });

    test('adjust never weakens the user choice', () {
      expect(AutoScrim.adjust(0.8, const [Colors.black]), 0.8);
      expect(
        AutoScrim.adjust(0.1, const [Colors.white]),
        AutoScrim.opacityForPalette(const [Colors.white]),
      );
      expect(AutoScrim.adjust(0.3, null), 0.3);
      expect(AutoScrim.adjust(0.3, const []), 0.3);
    });
  });
}
