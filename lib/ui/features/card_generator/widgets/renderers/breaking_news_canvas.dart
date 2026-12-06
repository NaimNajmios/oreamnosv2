import 'package:flutter/material.dart';
import 'package:oreamnos/config/theme/card_fonts.dart';
import 'package:oreamnos/config/theme/card_type.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/broadcast_background.dart';
import '../primitives/brand_footer.dart';
import '../../../../../domain/models/card_data.dart';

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

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(),
            EditableCanvasText(
              data.headline,
              fieldKey: 'headline',
              style: CardType.display.copyWith(
                color: Colors.white,
                fontSize: 40 * fontMultiplier,
                fontWeight: FontWeight.w900,
                height: 1.05,
                letterSpacing: -0.5,
              ),
              maxLines: 4,
              minFontSize: 12,
            ),
            if (data.subtext.isNotEmpty && data.subtext.isNotEmpty) ...[
              const SizedBox(height: 12),
              EditableCanvasText(
                data.subtext,
                fieldKey: 'subtext',
                style: config.font(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13,
                  height: 1.3,
                ),
                maxLines: 3,
                minFontSize: 9,
              ),
            ],
            const SizedBox(height: 16),
            if (data.name.isNotEmpty || data.handle.isNotEmpty) ...[
              Text(
                [
                  if (data.name.isNotEmpty) data.name,
                  if (data.handle.isNotEmpty) data.handle,
                ].join(' • '),
                style: CardFonts.jetBrainsMono(
                  color: Colors.white70,
                  fontSize: 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                BrandFooter(config: config, fallback: 'News Alert'),
                const Spacer(),
                if (data.metrics.isNotEmpty)
                  Text(
                    data.metrics,
                    style: CardFonts.jetBrainsMono(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 10,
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
