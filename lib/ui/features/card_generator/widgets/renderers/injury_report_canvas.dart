import 'package:flutter/material.dart' hide CardTheme;
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/config/theme/card_fonts.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/broadcast_background.dart';
import '../primitives/content_fit_resolver.dart';
import '../primitives/brand_footer.dart';
import '../../../../../domain/models/card_data.dart';
import '../fit_text.dart';

class InjuryReportCanvas extends StatelessWidget {
  const InjuryReportCanvas({
    super.key,
    required this.data,
    required this.config,
  });
  final InjuryReport data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    final density = ContentFitResolver.resolve(
      hero: data.teamName,
      listItems: data.injuries.length,
      exportSize: config.exportSize,
    );
    final injuries = data.injuries;

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: const EdgeInsets.all(24),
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
                    color: config.theme.alert.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.medical_services_rounded,
                        color: config.theme.alert,
                        size: 12,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'INJURY UPDATE',
                        style: CardFonts.jetBrainsMono(
                          color: config.theme.alert,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FitText(
              data.teamName,
              fieldKey: 'teamName',
              style: config.font(
                color: Colors.white,
                fontSize:
                    (density == ContentDensity.compact ? 17 : 22) *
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
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: injuries.isNotEmpty
                    ? ListView.separated(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: injuries.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 10, color: Colors.white12),
                        itemBuilder: (context, index) {
                          final item = injuries[index];
                          return Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FitText(
                                      item.playerName,
                                      style: config.font(
                                        color: Colors.white,
                                        fontSize:
                                            density == ContentDensity.compact
                                            ? 11
                                            : 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      maxLines: 1,
                                      minFontSize: 10,
                                    ),
                                    FitText(
                                      item.injury,
                                      style: config.font(
                                        color: CardTheme.ink60,
                                        fontSize:
                                            density == ContentDensity.compact
                                            ? 10
                                            : 11,
                                      ),
                                      maxLines: 1,
                                      minFontSize: 9,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 8),
            BrandFooter(config: config, fallback: 'Injury Watch'),
          ],
        ),
      ),
    );
  }
}
