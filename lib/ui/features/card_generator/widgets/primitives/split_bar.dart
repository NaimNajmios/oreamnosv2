import 'package:flutter/material.dart' hide CardTheme;

import '../../../../../config/theme/card_theme.dart';
import '../../../../../config/theme/card_type.dart';

/// Two-directional comparison bar (possession, shots, corners): home share
/// in the club accent, away share on a faint track. Values live outside
/// the bar so the track stays a clean 6px rule.
class SplitBar extends StatelessWidget {
  const SplitBar({
    super.key,
    required this.homeRatio,
    required this.homeColor,
    this.awayColor = CardTheme.surface2,
    this.height = 6,
  });

  /// Home share, 0–1.
  final double homeRatio;
  final Color homeColor;
  final Color awayColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ratio = homeRatio.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: Row(
            children: [
              Container(
                width: constraints.maxWidth * ratio,
                height: height,
                color: homeColor,
              ),
              Expanded(
                child: Container(height: height, color: awayColor),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One capped stat row: tracked-caps label left, split bar centre, tabular
/// `home – away` value right. Renderers show at most 3 of these per card.
class SplitStatRow extends StatelessWidget {
  const SplitStatRow({
    super.key,
    required this.label,
    required this.homeValue,
    required this.awayValue,
    required this.homeRatio,
    required this.homeColor,
    this.awayColor = CardTheme.surface2,
  });

  final String label;
  final String homeValue;
  final String awayValue;
  final double homeRatio;
  final Color homeColor;
  final Color awayColor;

  /// Extracts every number in a stat string ("62%", "14 - 9", "5–3").
  static List<double> parseNumbers(String raw) {
    return RegExp(r'\d+(?:\.\d+)?')
        .allMatches(raw)
        .map((m) => double.tryParse(m.group(0)!) ?? 0)
        .toList();
  }

  /// First two numbers as a home/away pair, or null when fewer than two.
  static ({double home, double away})? parsePair(String raw) {
    final numbers = parseNumbers(raw);
    if (numbers.length < 2) return null;
    return (home: numbers[0], away: numbers[1]);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CardType.label.copyWith(
              color: CardTheme.ink60,
              fontSize: 11,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SplitBar(
            homeRatio: homeRatio,
            homeColor: homeColor,
            awayColor: awayColor,
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 72,
          child: Text(
            '$homeValue – $awayValue',
            textAlign: TextAlign.end,
            maxLines: 1,
            style: CardType.numeric(
              CardType.label.copyWith(
                color: CardTheme.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
