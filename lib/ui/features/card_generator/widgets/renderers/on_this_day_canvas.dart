import 'package:flutter/material.dart';
import 'package:oreamnos/config/theme/card_fonts.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/broadcast_background.dart';
import '../primitives/content_fit_resolver.dart';
import '../primitives/brand_footer.dart';
import '../../../../../domain/models/card_data.dart';
import '../fit_text.dart';

class OnThisDayCanvas extends StatelessWidget {
  const OnThisDayCanvas({super.key, required this.data, required this.config});
  final OnThisDay data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    final density = ContentFitResolver.resolve(
      hero: data.headline,
      exportSize: config.exportSize,
    );

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: config.theme.warning.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.history_edu_rounded,
                        color: config.theme.warning,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'ON THIS DAY',
                        style: CardFonts.jetBrainsMono(
                          color: config.theme.warning,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (data.yearsAgo > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${data.yearsAgo} YEARS AGO',
                      style: CardFonts.jetBrainsMono(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const Spacer(),
            FitText(
              data.headline,
              fieldKey: 'headline',
              style: config.font(
                color: Colors.white,
                fontSize:
                    (density == ContentDensity.compact ? 17 : 22) *
                    fontMultiplier,
                fontWeight: FontWeight.w900,
                height: 1.15,
                shadows: config.textShadowRadius > 0
                    ? [
                        Shadow(
                          color: config.textShadowColor,
                          blurRadius: config.textShadowRadius,
                        ),
                      ]
                    : null,
              ),
              maxLines: density == ContentDensity.compact ? 3 : 4,
              minFontSize: 14,
            ),
            const SizedBox(height: 16),
            BrandFooter(config: config, fallback: 'On This Day'),
          ],
        ),
      ),
    );
  }
}
