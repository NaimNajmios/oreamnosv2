import 'package:flutter/material.dart' hide CardTheme;
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/config/theme/card_fonts.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/broadcast_background.dart';
import '../primitives/content_fit_resolver.dart';
import '../primitives/brand_footer.dart';
import '../../../../../domain/models/card_data.dart';
import '../fit_text.dart';
import '../editable_canvas_text.dart';

class MatchPreviewCanvas extends StatelessWidget {
  const MatchPreviewCanvas({
    super.key,
    required this.data,
    required this.config,
  });
  final MatchPreview data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    // Wide (16:9) canvases are short: compact vertical padding (Batch 4).
    final isWide = config.exportSize == ExportSize.wide;
    final density = ContentFitResolver.resolve(
      hero: '${data.homeTeam} ${data.awayTeam}',
      headline: data.competition,
      subtext: data.kickoffTime,
      exportSize: config.exportSize,
    );

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          isWide ? 14 : 26,
          20,
          isWide ? 14 : 26,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: FitText(
                      data.competition.isNotEmpty
                          ? data.competition.toUpperCase()
                          : 'MATCHDAY PREVIEW',
                      style: CardFonts.jetBrainsMono(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                      maxLines: 1,
                      minFontSize: 8,
                    ),
                  ),
                ),
                const Spacer(),
                if (data.kickoffTime.isNotEmpty)
                  Flexible(
                    child: FitText(
                      data.kickoffTime,
                      fieldKey: 'kickoffTime',
                      style: CardFonts.jetBrainsMono(
                        color: CardTheme.ink60,
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      minFontSize: 8,
                    ),
                  ),
              ],
            ),
            const Spacer(),
            // Matchup Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        EditableCanvasText(
                          data.homeTeam,
                          fieldKey: 'homeTeam',
                          style: config.font(
                            color: Colors.white,
                            fontSize:
                                (density == ContentDensity.compact ? 13 : 16) *
                                fontMultiplier,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          minFontSize: 10,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'VS',
                      style: CardFonts.jetBrainsMono(
                        color: config.theme.warning,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        EditableCanvasText(
                          data.awayTeam,
                          fieldKey: 'awayTeam',
                          style: config.font(
                            color: Colors.white,
                            fontSize:
                                (density == ContentDensity.compact ? 13 : 16) *
                                fontMultiplier,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          minFontSize: 10,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (data.stadium.isNotEmpty || data.matchTime.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (data.stadium.isNotEmpty)
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.stadium_outlined,
                            color: CardTheme.ink60,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FitText(
                              data.stadium,
                              style: config.font(
                                color: CardTheme.ink60,
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              minFontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (data.stadium.isNotEmpty && data.matchTime.isNotEmpty)
                    const SizedBox(width: 12),
                  if (data.matchTime.isNotEmpty)
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            color: CardTheme.ink60,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FitText(
                              data.matchTime,
                              style: config.font(
                                color: CardTheme.ink60,
                                fontSize: 11,
                              ),
                              maxLines: 1,
                              minFontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            BrandFooter(config: config, fallback: 'Match Preview'),
          ],
        ),
      ),
    );
  }
}
