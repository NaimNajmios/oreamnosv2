import 'package:flutter/material.dart';

import '../../../../../domain/models/card_config.dart';
import '../primitives/primitives.dart';
import '../../../../../domain/models/card_data.dart';

class MatchStatsComparisonCanvas extends StatelessWidget {
  const MatchStatsComparisonCanvas({
    super.key,
    required this.data,
    required this.config,
  });
  final MatchStatsComparison data;
  final CardConfig config;

  @override
  Widget build(BuildContext context) {
    final stats = data.stats;
    final density = ContentFitResolver.resolve(
      hero: stats.map((s) => s.label).join(' '),
      listItems: stats.length,
      exportSize: config.exportSize,
    );
    final maxRows = density == ContentDensity.compact
        ? 3
        : (density == ContentDensity.normal ? 4 : 5);

    return BroadcastBackground(
      config: config,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
                child: stats.isNotEmpty
                    ? ListView.separated(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: stats.length.clamp(0, maxRows),
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final s = stats[index];
                          return StatBar(
                            label: s.label,
                            homeValue: s.homeValue,
                            awayValue: s.awayValue,
                            homeColor: config.theme.accent,
                            awayColor: config.theme.alert,
                          );
                        },
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 8),
            BrandFooter(config: config, fallback: 'Match Stats'),
          ],
        ),
      ),
    );
  }
}
