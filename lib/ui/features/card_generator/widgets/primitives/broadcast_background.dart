import 'package:flutter/material.dart' hide CardTheme;

import '../../../../../config/theme/card_theme.dart';
import '../../../../../data/services/gradient_builder.dart';
import '../../../../../domain/models/card_config.dart';
import 'shader_grain_overlay.dart';
import 'vignette.dart';

/// Surface-aware card background (Broadcast Minimal).
///
/// - `solid`: flat [CardTheme.surface0]; no gradient, wash, vignette or
///   scrim. Depth comes from surface steps in the content, never shadow.
/// - `gradient`: the legacy layered broadcast look (diagonal gradient,
///   accent wash, vignette, legacy scrim).
/// - `grain`: solid + fixed-strength film grain over everything.
/// - `duotone` / `photoBand`: transparent, so the treated photo painted by
///   `CardBackgroundRenderer` underneath shows through; readability comes
///   from the discrete [ScrimStep] gradient only. Without a photo these
///   degrade to solid.
///
/// The custom photo itself (duotone matrix, band regions, pan/zoom crop)
/// is owned by `CardBackgroundRenderer`, which reads the same
/// [SurfaceMode] from generator state — one system, not two stacks.
class BroadcastBackground extends StatelessWidget {
  const BroadcastBackground({
    super.key,
    required this.config,
    required this.child,
    this.vignetteStrength = 0.2,
  });

  final CardConfig config;
  final Widget child;
  final double vignetteStrength;

  @override
  Widget build(BuildContext context) {
    final theme = config.theme;
    final hasCustomImage = config.backgroundImagePath != null;
    final mode = switch (config.surfaceMode) {
      SurfaceMode.duotone ||
      SurfaceMode.photoBand when !hasCustomImage => SurfaceMode.solid,
      final m => m,
    };

    return switch (mode) {
      SurfaceMode.solid => Container(color: CardTheme.surface0, child: child),
      SurfaceMode.grain => Container(
        color: CardTheme.surface0,
        child: ShaderGrainOverlay(strength: 0.06, child: child),
      ),
      SurfaceMode.duotone || SurfaceMode.photoBand => Stack(
        fit: StackFit.expand,
        children: [
          if (config.showScrim)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: GradientBuilder.scrimFor(
                      ScrimType.dark,
                      config.scrimStep.opacity,
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
      SurfaceMode.gradient => Container(
        decoration: BoxDecoration(
          gradient: hasCustomImage
              ? null
              : GradientBuilder.diagonal([theme.surface, theme.bg]),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Flat, team-tinted surface — no radial glow.
            if (!hasCustomImage)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.accent.withValues(alpha: 0.06),
                    ),
                  ),
                ),
              ),
            Vignette(strength: vignetteStrength),
            if (config.showScrim)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: GradientBuilder.scrimFor(
                        config.scrimType,
                        config.overlayOpacity,
                      ),
                    ),
                  ),
                ),
              ),
            child,
          ],
        ),
      ),
    };
  }
}
