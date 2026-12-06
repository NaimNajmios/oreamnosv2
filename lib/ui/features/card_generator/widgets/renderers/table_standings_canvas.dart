import 'package:flutter/material.dart' hide CardTheme;
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/config/theme/card_fonts.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/broadcast_background.dart';
import '../primitives/content_fit_resolver.dart';
import '../primitives/brand_footer.dart';
import '../../../../../domain/models/card_data.dart';
import '../fit_text.dart';

class TableStandingsCanvas extends StatelessWidget {
  const TableStandingsCanvas({
    super.key,
    required this.data,
    required this.config,
  });
  final TableStandings data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    // Wide (16:9) canvases are short: compact vertical padding (Batch 4).
    final isWide = config.exportSize == ExportSize.wide;
    final density = ContentFitResolver.resolve(
      hero: data.leagueName,
      headline: data.matchday,
      listItems: data.standings.length,
      exportSize: config.exportSize,
    );
    final rows = data.standings;

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          isWide ? 12 : 24,
          18,
          isWide ? 12 : 24,
        ),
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
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'STANDINGS',
                    style: CardFonts.jetBrainsMono(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const Spacer(),
                if (data.matchday.isNotEmpty)
                  Flexible(
                    child: FitText(
                      data.matchday,
                      fieldKey: 'matchday',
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
            const SizedBox(height: 10),
            FitText(
              data.leagueName,
              fieldKey: 'leagueName',
              style: config.font(
                color: Colors.white,
                fontSize:
                    (density == ContentDensity.compact ? 16 : 20) *
                    fontMultiplier,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
              maxLines: 2,
              minFontSize: 14,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Column(
                  children: [
                    // Header Row
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 6,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            child: Text(
                              '#',
                              style: CardFonts.jetBrainsMono(
                                color: CardTheme.ink38,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              'TEAM',
                              style: CardFonts.jetBrainsMono(
                                color: CardTheme.ink38,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 24,
                            child: Text(
                              'PL',
                              style: CardFonts.jetBrainsMono(
                                color: CardTheme.ink38,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          SizedBox(
                            width: 30,
                            child: Text(
                              'PTS',
                              style: CardFonts.jetBrainsMono(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 8, color: Colors.white12),
                    // Data Rows
                    Expanded(
                      child: rows.isNotEmpty
                          ? ListView.separated(
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: rows.length,
                              separatorBuilder: (_, _) => const Divider(
                                height: 6,
                                color: Colors.white10,
                              ),
                              itemBuilder: (context, index) {
                                final r = rows[index];
                                final isHighlighted =
                                    data.highlightedTeam.isNotEmpty &&
                                    r.teamName.toLowerCase().contains(
                                      data.highlightedTeam.toLowerCase(),
                                    );
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                    horizontal: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isHighlighted
                                        ? Colors.white.withValues(alpha: 0.15)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 22,
                                        child: Text(
                                          '${r.position}',
                                          style: CardFonts.jetBrainsMono(
                                            color: r.position <= 4
                                                ? config.theme.warning
                                                : CardTheme.ink60,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: FitText(
                                          r.teamName,
                                          style: config.font(
                                            color: Colors.white,
                                            fontSize:
                                                density ==
                                                    ContentDensity.compact
                                                ? 10
                                                : 12,
                                            fontWeight: isHighlighted
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          minFontSize: 9,
                                        ),
                                      ),
                                      SizedBox(
                                        width: 24,
                                        child: FitText(
                                          '${r.played}',
                                          style: CardFonts.jetBrainsMono(
                                            color: CardTheme.ink60,
                                            fontSize: 11,
                                          ),
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          minFontSize: 9,
                                        ),
                                      ),
                                      SizedBox(
                                        width: 30,
                                        child: FitText(
                                          '${r.points}',
                                          style: CardFonts.jetBrainsMono(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w900,
                                          ),
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          minFontSize: 9,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            BrandFooter(config: config, fallback: 'League Table'),
          ],
        ),
      ),
    );
  }
}
