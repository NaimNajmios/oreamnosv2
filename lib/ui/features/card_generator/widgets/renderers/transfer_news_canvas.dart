import 'package:flutter/material.dart' hide CardTheme;
import 'package:oreamnos/config/theme/card_theme.dart';

import '../../../../../domain/models/card_config.dart';
import '../../../../../domain/models/card_data.dart';
import '../fit_text.dart';
import '../../../../../domain/services/card_data_normalizer.dart';
import '../card_slot.dart';
import '../editable_canvas_text.dart';
import '../primitives/primitives.dart';

class TransferNewsCanvas extends StatelessWidget {
  const TransferNewsCanvas({
    super.key,
    required this.data,
    required this.config,
  });

  final TransferNews data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final fontMultiplier = config.fontSizeMultiplier;
    // Wide (16:9) canvases are short: compact padding/type/gaps so the fee
    // hero, route and footer all fit (verification pass, Batch 4).
    final isWide = config.exportSize == ExportSize.wide;
    final density = ContentFitResolver.resolve(
      hero: data.playerName,
      headline: '${data.fromTeam} ${data.toTeam}',
      subtext: data.quote,
      exportSize: config.exportSize,
    );

    final actionClean = CardDataNormalizer.cleanValue(data.action);
    final hasFee = CardDataNormalizer.cleanValue(data.fee).isNotEmpty;
    final hasContract = CardDataNormalizer.cleanValue(data.contractLength)
        .isNotEmpty;

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 26,
          vertical: isWide ? 6 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Kicker Bar
            Row(
              children: [
                Flexible(
                  child: FitText(
                    actionClean.isNotEmpty
                        ? actionClean.toUpperCase()
                        : 'TRANSFER NEWS',
                    style: CardTypography.kicker(
                      color: config.theme.success,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    minFontSize: 9,
                  ),
                ),
                const Spacer(),
                CardSlot(
                  value: data.feeCategory,
                  fieldKey: 'feeCategory',
                  child: FitText(
                    data.feeCategory.toUpperCase(),
                    style: CardTypography.meta(
                      color: CardTheme.ink60,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    minFontSize: 8,
                  ),
                ),
              ],
            ),

            const Spacer(),

            // Player Name with Broadcast Glow. The fee is the hero when
            // present (see docs/card-minimization-decisions.md); the name
            // shrinks to a supporting line and only leads fee-less posts
            // (signing/kit reveals).
            EditableCanvasText(
              data.playerName,
              fieldKey: 'playerName',
              enableGlow: true,
              style: config
                  .font(
                    fontSize:
                        (hasFee
                            ? (isWide ? 22 : 28)
                            : (density == ContentDensity.compact ? 36 : 48)) *
                        fontMultiplier,
                    fontWeight: FontWeight.w900,
                    height: 0.95,
                    letterSpacing: 0.5,
                  )
                  .merge(
                    const TextStyle(
                      fontFamily: 'BarlowCondensed',
                      fontWeight: FontWeight.w900,
                    ),
                  ),
              maxLines: density == ContentDensity.compact ? 2 : 3,
              minFontSize: 20,
            ),

            SizedBox(height: isWide ? 8 : 16),

            // Transfer Route (Seamless without borders)
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FROM',
                        style: CardTypography.kicker(
                          color: CardTheme.ink38,
                          fontSize: 9,
                        ),
                      ),
                      const SizedBox(height: 2),
                      EditableCanvasText(
                        data.fromTeam.isNotEmpty ? data.fromTeam : '',
                        fieldKey: 'fromTeam',
                        style: config.font(
                          fontSize: (isWide ? 13 : 16) * fontMultiplier,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        minFontSize: 11,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: SubjectGlow(
                    size: 36,
                    color: config.theme.success.withValues(alpha: 0.35),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: config.theme.success,
                      size: 20,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TO',
                        style: CardTypography.kicker(
                          color: CardTheme.ink38,
                          fontSize: 9,
                        ),
                      ),
                      const SizedBox(height: 2),
                      EditableCanvasText(
                        data.toTeam.isNotEmpty ? data.toTeam : '',
                        fieldKey: 'toTeam',
                        style: config.font(
                          fontSize: (isWide ? 13 : 16) * fontMultiplier,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        minFontSize: 11,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (hasFee || hasContract) ...[
              SizedBox(height: isWide ? 8 : 14),
              // Fee hero stacked over the contract meta so long fees never
              // push the row past the edges (verification pass, Batch 4).
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasFee)
                    FitText(
                      data.fee,
                      fieldKey: 'fee',
                      style: CardTypography.hero.copyWith(
                        fontSize: (isWide ? 36 : 54) * fontMultiplier,
                        color: config.theme.warning,
                        shadows: const [
                          Shadow(
                            color: Color(0x99000000),
                            blurRadius: 16,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      minFontSize: 20,
                    ),
                  if (hasFee && hasContract) const SizedBox(height: 4),
                  if (hasContract)
                    FitText(
                      '${data.contractLength} deal',
                      style: CardTypography.meta(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      minFontSize: 10,
                    ),
                ],
              ),
            ],

            SizedBox(height: isWide ? 8 : 14),

            // Footer
            Row(
              children: [
                BrandFooter(config: config, fallback: 'Transfer Center'),
                const Spacer(),
                CardSlot(
                  value: data.transferType,
                  fieldKey: 'transferType',
                  child: FitText(
                    data.transferType.toUpperCase(),
                    style: CardTypography.meta(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 10,
                    ),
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
