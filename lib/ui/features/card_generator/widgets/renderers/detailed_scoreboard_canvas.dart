import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter/material.dart' hide CardTheme;

import '../../../../../config/theme/card_theme.dart';
import '../../../../../config/theme/card_type.dart';
import '../../../../../domain/models/card_config.dart';
import '../../../../../domain/models/card_data.dart';
import '../../../../../domain/services/card_data_normalizer.dart';
import '../card_slot.dart';
import '../editable_canvas_text.dart';
import '../primitives/primitives.dart';

/// Broadcast Minimal Detailed Scoreboard (redesign prototype / template).
///
/// Composition rules from the redesign:
/// - exactly one hero (the score, tabular, no shadow/glow);
/// - crests + tracked team names either side of it;
/// - at most **3** split stat bars (possession → shots → corners → fouls,
///   in that priority) plus at most 2 meta lines — everything else the
///   model carries (cards, assists, …) stays in the data, off the card;
/// - shared [CardChrome] top bar / hairlines / footer; the footer left
///   slot carries attendance, the right slot the configured `@handle`;
/// - `wide` compacts to horizontal crest+name units with one full-width
///   stat bar, because a 16:9 canvas (380×214) has no room to stack in.
class DetailedScoreboardCanvas extends StatelessWidget {
  const DetailedScoreboardCanvas({
    super.key,
    required this.data,
    required this.config,
  });

  final DetailedScoreboard data;
  final CardConfig config;

  String _clean(String value) => CardDataNormalizer.cleanValue(value);

  String _fmt(double value) =>
      value == value.roundToDouble() ? '${value.toInt()}' : '$value';

  /// One display-ready split stat, parsed from a free-form LLM string.
  ({String home, String away, double ratio})? _pairStat(String raw) {
    final pair = SplitStatRow.parsePair(_clean(raw));
    if (pair == null) return null;
    final total = pair.home + pair.away;
    if (total <= 0) return null;
    return (
      home: _fmt(pair.home),
      away: _fmt(pair.away),
      ratio: (pair.home / total).clamp(0.0, 1.0),
    );
  }

  /// Possession accepts either "62 - 38" or a single "62%" / "0.62".
  ({String home, String away, double ratio})? _possessionStat() {
    final pair = _pairStat(data.possession);
    if (pair != null) return pair;
    final numbers = SplitStatRow.parseNumbers(_clean(data.possession));
    if (numbers.isEmpty) return null;
    final value = numbers.first;
    if (value > 1) {
      final home = value.clamp(0.0, 100.0);
      return (home: _fmt(home), away: _fmt(100 - home), ratio: home / 100);
    }
    final home = value.clamp(0.0, 1.0);
    return (home: _fmt(home * 100), away: _fmt((1 - home) * 100), ratio: home);
  }

  @override
  Widget build(BuildContext context) {
    final multiplier = config.fontSizeMultiplier;
    final theme = config.theme;
    final isWide = config.exportSize == ExportSize.wide;
    final density = ContentFitResolver.resolve(
      hero: '${data.homeScore} - ${data.awayScore}',
      headline: '${data.homeTeam} ${data.awayTeam}',
      subtext: '${data.homeScorers} ${data.awayScorers}',
      exportSize: config.exportSize,
    );
    final compact = isWide || density == ContentDensity.compact;

    final possession = _possessionStat();
    final shots = _pairStat(data.shotsOnTarget);
    final corners = _pairStat(data.corners);
    final fouls = _pairStat(data.fouls);

    final statRows = <Widget>[
      if (possession != null)
        SplitStatRow(
          label: 'Possession',
          homeValue: '${possession.home}%',
          awayValue: '${possession.away}%',
          homeRatio: possession.ratio,
          homeColor: theme.accent,
        ),
      if (shots != null)
        SplitStatRow(
          label: 'Shots',
          homeValue: shots.home,
          awayValue: shots.away,
          homeRatio: shots.ratio,
          homeColor: theme.accent,
        ),
      if (corners != null)
        SplitStatRow(
          label: 'Corners',
          homeValue: corners.home,
          awayValue: corners.away,
          homeRatio: corners.ratio,
          homeColor: theme.accent,
        ),
      if (fouls != null)
        SplitStatRow(
          label: 'Fouls',
          homeValue: fouls.home,
          awayValue: fouls.away,
          homeRatio: fouls.ratio,
          homeColor: theme.accent,
        ),
    ].take(compact ? 1 : 3).toList();

    // At most 2 meta lines: shootout result outranks referee.
    final metaLines = <String>[
      if (_clean(data.penaltyShootout).isNotEmpty) _clean(data.penaltyShootout),
      if (_clean(data.referee).isNotEmpty) 'Ref: ${_clean(data.referee)}',
    ].take(2).toList();

    final heroScore = AutoSizeText(
      '${data.homeScore} – ${data.awayScore}',
      textAlign: TextAlign.center,
      maxLines: 1,
      minFontSize: compact ? 18 : 32,
      maxFontSize: (compact ? 56 : 96) * multiplier,
      style: CardType.hero.copyWith(color: CardTheme.ink),
    );

    Widget teamColumn(String name, String scorers, String fieldKey) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CrestBadge(label: name, size: compact ? 30 : 44, color: theme.accent),
          const SizedBox(height: 8),
          EditableCanvasText(
            name,
            fieldKey: fieldKey,
            textAlign: TextAlign.center,
            style: CardType.title.copyWith(
              color: CardTheme.ink,
              fontSize: 20 * multiplier,
              fontWeight: FontWeight.w800,
            ),
            maxLines: 2,
            minFontSize: 11,
          ),
          if (!compact && _clean(scorers).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _clean(scorers),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: CardType.label.copyWith(
                color: CardTheme.ink60,
                fontSize: 11,
              ),
            ),
          ],
        ],
      );
    }

    // Wide (16:9) has no vertical room to stack crest-over-name columns or
    // to split hero/stats into narrow columns: teams become horizontal
    // crest+name units and the single stat bar spans the full width.
    Widget wideTeam(String name, String fieldKey, TextAlign align) {
      final nameText = EditableCanvasText(
        name,
        fieldKey: fieldKey,
        textAlign: align,
        style: CardType.title.copyWith(
          color: CardTheme.ink,
          fontSize: 16 * multiplier,
          fontWeight: FontWeight.w800,
        ),
        maxLines: 1,
        minFontSize: 8,
      );
      return Row(
        children: [
          if (align == TextAlign.left) ...[
            CrestBadge(label: name, size: 30, color: theme.accent),
            const SizedBox(width: 6),
            Expanded(child: nameText),
          ] else ...[
            Expanded(child: nameText),
            const SizedBox(width: 6),
            CrestBadge(label: name, size: 30, color: theme.accent),
          ],
        ],
      );
    }

    final wideHeroRow = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: wideTeam(data.homeTeam, 'homeTeam', TextAlign.left),
        ),
        Expanded(flex: 2, child: heroScore),
        Expanded(
          flex: 3,
          child: wideTeam(data.awayTeam, 'awayTeam', TextAlign.right),
        ),
      ],
    );

    final heroRow = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 3,
          child: teamColumn(data.homeTeam, data.homeScorers, 'homeTeam'),
        ),
        Expanded(flex: 3, child: heroScore),
        Expanded(
          flex: 3,
          child: teamColumn(data.awayTeam, data.awayScorers, 'awayTeam'),
        ),
      ],
    );

    final statsColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < statRows.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          statRows[i],
        ],
        for (final line in metaLines) ...[
          const SizedBox(height: 12),
          Text(
            line,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CardType.label.copyWith(
              color: CardTheme.ink60,
              fontSize: 11,
            ),
          ),
        ],
      ],
    );

    final content = isWide
        ? Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              wideHeroRow,
              if (statRows.isNotEmpty) ...[
                const SizedBox(height: 14),
                statsColumn,
              ],
            ],
          )
        : Column(
            children: [
              const Spacer(),
              heroRow,
              if (statRows.isNotEmpty || metaLines.isNotEmpty) ...[
                const SizedBox(height: 20),
                const SizedBox(
                  height: 1,
                  child: ColoredBox(color: CardTheme.hairline),
                ),
                const SizedBox(height: 16),
                statsColumn,
              ],
              const Spacer(),
            ],
          );

    final competition = _clean(data.competition);
    final matchStatus = _clean(data.matchStatus);

    return BroadcastBackground(
      config: config,
      child: CardChrome(
        config: config,
        crestLabel: _clean(data.homeTeam),
        kicker: competition.isNotEmpty ? competition : 'Match Result',
        trailing: matchStatus.isEmpty
            ? null
            : CardSlot(
                value: data.matchStatus,
                fieldKey: 'matchStatus',
                child: Text(
                  matchStatus.toUpperCase(),
                  style: CardType.label.copyWith(
                    color: theme.positive,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
        footerLeft: CardSlot(
          value: data.attendance,
          fieldKey: 'attendance',
          child: Text(
            'Att ${_clean(data.attendance)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CardType.label.copyWith(
              color: CardTheme.ink38,
              fontSize: 11,
            ),
          ),
        ),
        child: content,
      ),
    );
  }
}
