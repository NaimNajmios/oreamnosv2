import 'package:flutter/material.dart' hide CardTheme;
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/config/theme/card_fonts.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/brand_footer.dart';
import '../../../../../domain/models/card_data.dart';
import '../primitives/broadcast_background.dart';
import '../primitives/content_fit_resolver.dart';
import '../editable_canvas_text.dart';
import '../fit_text.dart';

/// Minimal player spotlight (see docs/card-minimization-decisions.md):
/// hero = player name; supporting = club, GOALS/ASSISTS pills, and the
/// quote/shortlist line (keyQuote, revived for player-of-the-match posts).
/// Rating badge, position, appearances pill and the keyAction chip were
/// removed in the template-minimization pass.
class PlayerSpotlightCanvas extends StatelessWidget {
  const PlayerSpotlightCanvas({
    super.key,
    required this.data,
    required this.config,
  });
  final PlayerSpotlight data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    // Wide (16:9) canvases are short: fewer name/quote lines so the stat
    // pills and footer still fit (verification pass, Batch 4).
    final isWide = config.exportSize == ExportSize.wide;
    final density = ContentFitResolver.resolve(
      hero: data.playerName,
      headline: data.club,
      subtext: data.keyQuote,
      exportSize: config.exportSize,
    );

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, isWide ? 8 : 26, 20, isWide ? 8 : 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'PLAYER SPOTLIGHT',
                style: CardFonts.jetBrainsMono(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ),
            const Spacer(),
            EditableCanvasText(
              data.playerName,
              fieldKey: 'playerName',
              style: config.font(
                color: Colors.white,
                fontSize:
                    (isWide
                        ? 18
                        : (density == ContentDensity.compact ? 21 : 26)) *
                    fontMultiplier,
                fontWeight: FontWeight.w900,
                height: 1.1,
                shadows: config.textShadowRadius > 0
                    ? [
                        Shadow(
                          color: config.textShadowColor,
                          blurRadius: config.textShadowRadius,
                        ),
                      ]
                    : null,
              ),
              maxLines: isWide ? 2 : 3,
              minFontSize: 12,
            ),
            if (data.club.isNotEmpty) ...[
              SizedBox(height: isWide ? 4 : 6),
              FitText(
                data.club,
                fieldKey: 'club',
                style: config.font(
                  color: CardTheme.ink60,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                minFontSize: 10,
              ),
            ],
            if (data.goals > 0 || data.assists > 0) ...[
              SizedBox(height: isWide ? 6 : 12),
              Row(
                children: [
                  if (data.goals > 0) ...[
                    _buildStatBox('${data.goals}', 'GOALS'),
                    const SizedBox(width: 8),
                  ],
                  if (data.assists > 0)
                    _buildStatBox('${data.assists}', 'ASSISTS'),
                ],
              ),
            ],
            if (data.keyQuote.isNotEmpty) ...[
              SizedBox(height: isWide ? 6 : 12),
              FitText(
                data.keyQuote,
                fieldKey: 'keyQuote',
                style: config
                    .font(color: CardTheme.ink60, fontSize: 13, height: 1.3)
                    .copyWith(fontStyle: FontStyle.italic),
                maxLines: isWide
                    ? 1
                    : (density == ContentDensity.compact ? 2 : 3),
                minFontSize: 10,
              ),
            ],
            SizedBox(height: isWide ? 8 : 16),
            BrandFooter(config: config, fallback: 'Spotlight'),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBox(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        children: [
          FitText(
            value,
            style: CardFonts.jetBrainsMono(
              color: config.theme.warning,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
            maxLines: 1,
            minFontSize: 10,
          ),
          Text(
            label,
            style: CardFonts.jetBrainsMono(
              color: CardTheme.ink38,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
