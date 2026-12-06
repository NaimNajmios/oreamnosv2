import 'package:flutter/material.dart';

import '../../../../../domain/models/card_config.dart';
import '../../../../../domain/models/card_data.dart';
import '../fit_text.dart';
import '../primitives/primitives.dart';

class TopStatsCanvas extends StatelessWidget {
  const TopStatsCanvas({super.key, required this.data, required this.config});

  final TopStats data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    // Wide (16:9) canvases are short: compact padding/values/gaps
    // (verification pass, Batch 4).
    final isWide = config.exportSize == ExportSize.wide;
    final stats = data.stats;
    final density = ContentFitResolver.resolve(
      hero: stats.map((s) => s.value).join(' '),
      headline: data.matchContext,
      listItems: stats.length,
      exportSize: config.exportSize,
    );

    final maxItems = density == ContentDensity.compact
        ? 2
        : (density == ContentDensity.normal ? 3 : 4);
    final visibleStats = stats.take(maxItems).toList();

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 26,
          vertical: isWide ? 12 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Kicker
            Text(
              'TOP STATS',
              style: CardTypography.kicker(
                color: config.theme.warning,
                fontSize: 11,
              ),
            ),

            const SizedBox(height: 12),
            const FadeHairline(opacity: 0.2),
            const Spacer(),

            // Stat Column with Hero Values (Negative space separation)
            if (visibleStats.isNotEmpty)
              ...visibleStats.asMap().entries.map((entry) {
                final index = entry.key;
                final s = entry.value;
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index < visibleStats.length - 1
                        ? (isWide
                              ? 8
                              : (density == ContentDensity.compact ? 12 : 18))
                        : 0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Hero Number (FitText scales down instead of overflowing)
                      Flexible(
                        child: FitText(
                          s.value,
                          style: CardTypography.hero.copyWith(
                            fontSize:
                                (isWide
                                    ? 30
                                    : (density == ContentDensity.compact
                                          ? 42
                                          : 56)) *
                                fontMultiplier,
                            color: config.theme.warning,
                            shadows: const [
                              Shadow(
                                color: Color(0x99000000),
                                blurRadius: 20,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          minFontSize: 16,
                        ),
                      ),
                      const SizedBox(width: 14),
                      // Label
                      Expanded(
                        child: FitText(
                          s.label.toUpperCase(),
                          style: CardTypography.kicker(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          minFontSize: 9,
                        ),
                      ),
                    ],
                  ),
                );
              })
            else
              const SizedBox.shrink(),

            const Spacer(),
            const SizedBox(height: 12),

            // Footer
            Row(
              children: [BrandFooter(config: config, fallback: 'Stats Center')],
            ),
          ],
        ),
      ),
    );
  }
}
