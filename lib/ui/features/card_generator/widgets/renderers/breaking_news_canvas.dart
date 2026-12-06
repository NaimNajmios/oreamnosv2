import 'package:flutter/material.dart' hide CardTheme;
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/config/theme/card_fonts.dart';
import 'package:oreamnos/config/theme/card_type.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/broadcast_background.dart';
import '../primitives/content_fit_resolver.dart';
import '../primitives/brand_footer.dart';
import '../../../../../domain/models/card_data.dart';
import '../fit_text.dart';

import '../editable_canvas_text.dart';

class BreakingNewsCanvas extends StatelessWidget {
  const BreakingNewsCanvas({
    super.key,
    required this.data,
    required this.config,
  });
  final BreakingNews data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    // Wide (16:9) canvases are short: compact padding/type so headline,
    // summary and footer all fit (verification pass, Batch 4).
    final isWide = config.exportSize == ExportSize.wide;
    final density = ContentFitResolver.resolve(
      hero: data.headline,
      subtext: data.subtext,
      exportSize: config.exportSize,
    );

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, isWide ? 8 : 26, 20, isWide ? 8 : 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(),
            EditableCanvasText(
              data.headline,
              fieldKey: 'headline',
              style: CardType.display.copyWith(
                color: Colors.white,
                fontSize:
                    (isWide
                        ? 24
                        : (density == ContentDensity.compact ? 32 : 40)) *
                    fontMultiplier,
                fontWeight: FontWeight.w900,
                height: 1.05,
                letterSpacing: -0.5,
              ),
              maxLines: isWide
                  ? 3
                  : (density == ContentDensity.compact ? 3 : 4),
              minFontSize: 12,
            ),
            if (data.subtext.isNotEmpty && data.subtext.isNotEmpty) ...[
              const SizedBox(height: 12),
              EditableCanvasText(
                data.subtext,
                fieldKey: 'subtext',
                style: config.font(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: density == ContentDensity.compact ? 12 : 13,
                  height: 1.3,
                ),
                maxLines: isWide ? 2 : 3,
                minFontSize: 9,
              ),
            ],
            const SizedBox(height: 16),
            if (data.name.isNotEmpty || data.handle.isNotEmpty) ...[
              FitText(
                [
                  if (data.name.isNotEmpty) data.name,
                  if (data.handle.isNotEmpty) data.handle,
                ].join(' • '),
                style: CardFonts.jetBrainsMono(
                  color: CardTheme.ink60,
                  fontSize: 11,
                ),
                maxLines: 1,
                minFontSize: 9,
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                BrandFooter(config: config, fallback: 'News Alert'),
                const Spacer(),
                if (data.metrics.isNotEmpty)
                  Flexible(
                    child: FitText(
                      data.metrics,
                      fieldKey: 'metrics',
                      style: CardFonts.jetBrainsMono(
                        color: Colors.white.withValues(alpha: 0.6),
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      minFontSize: 8,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
