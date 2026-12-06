import 'package:flutter/material.dart';

import '../models/card_config.dart';

/// Picks a scrim strength from the image palette so text keeps contrast.
abstract final class AutoScrim {
  static const double minOpacity = 0.25;
  static const double maxOpacity = 0.85;

  /// Brighter palettes need a darker scrim.
  static double opacityForPalette(
    List<Color> palette, {
    double min = minOpacity,
    double max = maxOpacity,
  }) {
    if (palette.isEmpty) return min;
    final average =
        palette.fold<double>(0, (sum, c) => sum + c.computeLuminance()) /
        palette.length;
    return (average * 1.4 + 0.15).clamp(min, max);
  }

  /// The weakest [ScrimStep] whose opacity meets [opacityForPalette] for
  /// the sampled palette. Lets the discrete preset system (duotone/photo
  /// band surfaces) share the same luminance floor as the legacy scrim.
  static ScrimStep requiredStep(List<Color>? palette) {
    if (palette == null || palette.isEmpty) return ScrimStep.soft;
    final needed = opacityForPalette(palette);
    if (needed <= ScrimStep.soft.opacity) return ScrimStep.soft;
    if (needed <= ScrimStep.medium.opacity) return ScrimStep.medium;
    return ScrimStep.strong;
  }

  /// Per-channel average of a sampled palette, as a representative colour
  /// for contrast measurement against dominant (white) card text.
  static Color averageColor(List<Color> palette) {
    if (palette.isEmpty) return const Color(0xFF0B0E13);
    var r = 0;
    var g = 0;
    var b = 0;
    for (final c in palette) {
      r += (c.r * 255).round();
      g += (c.g * 255).round();
      b += (c.b * 255).round();
    }
    final n = palette.length;
    return Color.fromARGB(255, r ~/ n, g ~/ n, b ~/ n);
  }

  /// Never weakens the user's chosen scrim; only raises it when the sampled
  /// image is too bright for readable text.
  static double adjust(double userOpacity, List<Color>? palette) {
    if (palette == null || palette.isEmpty) return userOpacity;
    return userOpacity > opacityForPalette(palette)
        ? userOpacity
        : opacityForPalette(palette);
  }
}
