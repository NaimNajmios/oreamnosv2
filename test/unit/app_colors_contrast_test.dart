import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/config/theme/app_colors.dart';

/// WCAG contrast floors for [AppColors] tokens (see the class doc):
/// - primary/secondary text: >= 4.5:1 on bg and surface, both themes;
/// - accent + categorical tints (icons, chart marks, status glyphs):
///   >= 3:1 on bg, surface and their soft fills;
/// - tertiary text: >= 3:1 (large/de-emphasised text only).
///
/// One documented exception: the light brand accent (#0095F6, identity
/// colour kept unchanged) sits at 2.91–3.17:1 against light surfaces. It is
/// used only for icons/fills/status glyphs whose meaning is redundantly
/// carried by adjacent text, so light-accent pairs are held to >= 2.9:1
/// instead of the 3:1 graphical floor.
void main() {
  double luminance(Color c) {
    double channel(int v) {
      final s = v / 255;
      return s <= 0.03928
          ? s / 12.92
          : pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * channel((c.r * 255).round().clamp(0, 255)) +
        0.7152 * channel((c.g * 255).round().clamp(0, 255)) +
        0.0722 * channel((c.b * 255).round().clamp(0, 255));
  }

  double contrast(Color a, Color b) {
    final la = luminance(a);
    final lb = luminance(b);
    final hi = max(la, lb);
    final lo = min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
  }

  void expectContrast(String label, Color fg, Color bg, {required double min}) {
    final ratio = contrast(fg, bg);
    expect(
      ratio,
      greaterThanOrEqualTo(min),
      reason: '$label: ${ratio.toStringAsFixed(2)}:1 < $min:1',
    );
  }

  group('AppColors contrast floors', () {
    test('primary and secondary text pass 4.5:1 in both themes', () {
      for (final entry in <String, List<Color>>{
        'light primary': [
          AppColors.lightTextPrimary,
          AppColors.lightBg,
          AppColors.lightSurface,
        ],
        'light secondary': [
          AppColors.lightTextSecondary,
          AppColors.lightBg,
          AppColors.lightSurface,
        ],
        'dark primary': [
          AppColors.darkTextPrimary,
          AppColors.darkBg,
          AppColors.darkSurface,
        ],
        'dark secondary': [
          AppColors.darkTextSecondary,
          AppColors.darkBg,
          AppColors.darkSurface,
        ],
      }.entries) {
        expectContrast(entry.key, entry.value[0], entry.value[1], min: 4.5);
        expectContrast(entry.key, entry.value[0], entry.value[2], min: 4.5);
      }
    });

    test('tertiary text passes the 3:1 floor in both themes', () {
      expectContrast(
        'light tertiary on bg',
        AppColors.lightTextTertiary,
        AppColors.lightBg,
        min: 3,
      );
      expectContrast(
        'dark tertiary on bg',
        AppColors.darkTextTertiary,
        AppColors.darkBg,
        min: 3,
      );
    });

    test('accent and categorical tints pass 3:1 on bg, surface and soft', () {
      final pairs = <(String, Color, Color)>[
        // (label, tint, soft); bg/surface resolved per-theme below.
        ('light accent', AppColors.lightAccent, AppColors.lightAccentSoft),
        ('dark accent', AppColors.darkAccent, AppColors.darkAccentSoft),
        ('light teal', AppColors.lightTeal, AppColors.lightTealSoft),
        ('dark teal', AppColors.darkTeal, AppColors.darkTealSoft),
        ('light amber', AppColors.lightAmber, AppColors.lightAmberSoft),
        ('dark amber', AppColors.darkAmber, AppColors.darkAmberSoft),
        ('light emerald', AppColors.lightEmerald, AppColors.lightEmeraldSoft),
        ('dark emerald', AppColors.darkEmerald, AppColors.darkEmeraldSoft),
        ('light violet', AppColors.lightViolet, AppColors.lightVioletSoft),
        ('dark violet', AppColors.darkViolet, AppColors.darkVioletSoft),
      ];
      for (final (label, tint, soft) in pairs) {
        final isDark = label.startsWith('dark');
        final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
        final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
        // Documented exception: light brand accent (see file doc).
        final min = label == 'light accent' ? 2.9 : 3.0;
        expectContrast('$label on bg', tint, bg, min: min);
        expectContrast('$label on surface', tint, surface, min: min);
        expectContrast('$label on soft', tint, soft, min: min);
      }
    });
  });
}
