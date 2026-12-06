import 'package:freezed_annotation/freezed_annotation.dart';

import 'card_template.dart';

part 'card_data.freezed.dart';
part 'card_data.g.dart';

// Helper nested types
@freezed
abstract class StatItem with _$StatItem {
  const factory StatItem({
    required String label,
    required String value,
    @Default('') String context,
  }) = _StatItem;
  factory StatItem.fromJson(Map<String, dynamic> json) =>
      _$StatItemFromJson(json);
}

@freezed
abstract class ComparisonStat with _$ComparisonStat {
  const factory ComparisonStat({
    required String label,
    required String homeValue,
    required String awayValue,
  }) = _ComparisonStat;
  factory ComparisonStat.fromJson(Map<String, dynamic> json) =>
      _$ComparisonStatFromJson(json);
}

@freezed
abstract class LineupPlayer with _$LineupPlayer {
  const factory LineupPlayer({required String number, required String name}) =
      _LineupPlayer;
  factory LineupPlayer.fromJson(Map<String, dynamic> json) =>
      _$LineupPlayerFromJson(json);
}

@freezed
abstract class TableRow with _$TableRow {
  const factory TableRow({
    required int position,
    required String teamName,
    required int played,
    required int won,
    required int drawn,
    required int lost,
    required int points,
    @Default('') String form,
  }) = _TableRow;
  factory TableRow.fromJson(Map<String, dynamic> json) =>
      _$TableRowFromJson(json);
}

@freezed
abstract class InjuryItem with _$InjuryItem {
  const factory InjuryItem({
    required String playerName,
    required String injury,
    required String status,
    @Default('') String position,
    @Default('') String recoveryPercentage,
    @Default(false) bool isLongTerm,
    @Default(false) bool surgeryRequired,
  }) = _InjuryItem;
  factory InjuryItem.fromJson(Map<String, dynamic> json) =>
      _$InjuryItemFromJson(json);
}

@freezed
sealed class CardData with _$CardData {
  const CardData._();

  const factory CardData.playerSpotlight({
    required String playerName,
    @Default('') String club,
    @Default('') String position,
    @Default(0.0) double rating,
    @Default(0) int goals,
    @Default(0) int assists,
    @Default(0) int minutesPlayed,
    @Default('') String keyAction,
    @Default('') String keyQuote,
    @Default('') String nationality,
    @Default(0) int appearances,
    @Default(0) int cleanSheets,
    @Default(0) int passes,
    @Default(0) int tackles,
    CardTemplate? suggestedTemplate,
  }) = PlayerSpotlight;

  const factory CardData.headlineQuote({
    required String headline,
    required String subtext,
    @Default('') String quoteAuthor,
    @Default('') String authorTitle,
    @Default('') String category,
    @Default('') String relatedTeams,
    CardTemplate? suggestedTemplate,
  }) = HeadlineQuote;

  const factory CardData.topStats({
    @Default('') String matchContext,
    @Default([]) List<StatItem> stats,
    CardTemplate? suggestedTemplate,
  }) = TopStats;

  const factory CardData.transferNews({
    required String playerName,
    @Default('') String action,
    @Default('') String fromTeam,
    @Default('') String toTeam,
    @Default('') String fee,
    @Default('') String contractLength,
    @Default('') String transferType,
    @Default('') String quote,
    @Default('') String feeCategory,
    @Default(false) bool medicalCompleted,
    @Default(false) bool workPermit,
    @Default('') String agentName,
    CardTemplate? suggestedTemplate,
  }) = TransferNews;

  const factory CardData.breakingNews({
    @Default('🚨 BREAKING') String label,
    required String headline,
    @Default('') String subtext,
    @Default(3) int impactRating,
    @Default('') String relatedTeams,
    // Social-absorption identity (see docs/card-minimization-decisions.md):
    // rendered as a footer identity line + metrics trailing slot.
    @Default('') String name,
    @Default('') String handle,
    @Default('') String metrics,
    CardTemplate? suggestedTemplate,
  }) = BreakingNews;

  const factory CardData.matchPreview({
    @Default('') String competition,
    required String homeTeam,
    required String awayTeam,
    @Default('') String homeForm,
    @Default('') String awayForm,
    @Default('') String matchTime,
    @Default('') String stadium,
    @Default('') String referee,
    @Default('') String tvChannel,
    @Default('') String kickoffTime,
    @Default('') String weather,
    @Default('') String capacity,
    CardTemplate? suggestedTemplate,
  }) = MatchPreview;

  const factory CardData.detailedScoreboard({
    required String homeTeam,
    required String awayTeam,
    @Default(0) int homeScore,
    @Default(0) int awayScore,
    @Default('') String homeScorers,
    @Default('') String awayScorers,
    @Default('') String possession,
    @Default('') String shotsOnTarget,
    @Default('') String competition,
    @Default('') String matchStatus,
    @Default('') String corners,
    @Default('') String fouls,
    @Default('') String yellowCards,
    @Default('') String redCards,
    @Default('') String attendance,
    @Default('') String referee,
    @Default('') String penaltyShootout,
    @Default('') String assistProviders,
    CardTemplate? suggestedTemplate,
  }) = DetailedScoreboard;

  const factory CardData.onThisDay({
    @Default('') String dateLabel,
    @Default(0) int yearsAgo,
    @Default('') String competition,
    @Default('') String headline,
    @Default([]) List<StatItem> keyStats,
    @Default('') String venue,
    @Default('') String attendance,
    @Default('') String result,
    @Default('') String significance,
    CardTemplate? suggestedTemplate,
  }) = OnThisDay;

  const factory CardData.startingXI({
    @Default('') String teamName,
    @Default('') String formation,
    @Default([]) List<LineupPlayer> starters,
    @Default([]) List<LineupPlayer> subs,
    @Default('') String manager,
    @Default('') String averageAge,
    @Default('') String keyAbsences,
    @Default('') String captain,
    @Default('') String viceCaptain,
    @Default('') String tactics,
    @Default('') String injuredPlayers,
    @Default('') String suspendedPlayers,
    CardTemplate? suggestedTemplate,
  }) = StartingXI;

  const factory CardData.matchStatsComparison({
    @Default('') String homeTeam,
    @Default('') String awayTeam,
    @Default([]) List<ComparisonStat> stats,
    CardTemplate? suggestedTemplate,
  }) = MatchStatsComparison;

  const factory CardData.tableStandings({
    @Default('') String leagueName,
    @Default('') String matchday,
    @Default([]) List<TableRow> standings,
    @Default('') String highlightedTeam,
    @Default(4) int promotionZone,
    @Default(18) int relegationZone,
    @Default('') String gamesInHand,
    @Default('') String pointsBehindLeader,
    @Default('') String topScorer,
    @Default('') String topAssists,
    CardTemplate? suggestedTemplate,
  }) = TableStandings;

  const factory CardData.injuryReport({
    @Default('') String teamName,
    @Default('') String reportDate,
    @Default([]) List<InjuryItem> injuries,
    @Default([]) List<InjuryItem> doubtfits,
    @Default([]) List<InjuryItem> returns,
    @Default('') String nextMatch,
    @Default('') String recoveryPercentage,
    CardTemplate? suggestedTemplate,
  }) = InjuryReport;

  // Sparse lightweight fallback — used when LLM returns old generic schema
  const factory CardData.sparse({
    @Default('') String headline,
    @Default('') String subtext,
    String? microStat,
    CardTemplate? suggestedTemplate,
  }) = SparseCard;

  factory CardData.fromJson(Map<String, dynamic> json) =>
      _$CardDataFromJson(_legacyConvert(json));

  /// Remaps pre-minimization payloads (removed templates/variants) onto their
  /// surviving replacements so old snapshots and drafts still open instead of
  /// crashing on an unknown `runtimeType` or `suggestedTemplate`.
  static Map<String, dynamic> _legacyConvert(Map<String, dynamic> json) {
    String s(Object? v) => v?.toString() ?? '';
    List<dynamic> listOf(Object? v) => v is List ? v : const [];

    final out = Map<String, dynamic>.from(json);
    final suggested = json['suggestedTemplate']?.toString();
    if (suggested != null &&
        !CardTemplate.all.any((t) => t.name == suggested)) {
      out['suggestedTemplate'] = CardTemplate.fromLegacy(suggested).name;
    }

    switch (json['runtimeType']?.toString() ?? '') {
      case 'socialPost':
        return {
          'runtimeType': 'breakingNews',
          'headline': s(json['content']),
          'subtext': '',
          'name': s(json['name']),
          'handle': s(json['handle']),
          'metrics': s(json['metrics']),
          'suggestedTemplate': 'breakingNews',
        };
      case 'rivalry':
        final p1 = listOf(json['player1Stats']);
        final p2 = listOf(json['player2Stats']);
        final count = p1.length > p2.length ? p1.length : p2.length;
        final stats = [
          for (var i = 0; i < count; i++)
            {
              'label': s(
                i < p1.length && p1[i] is Map
                    ? (p1[i] as Map)['label']
                    : (i < p2.length && p2[i] is Map
                          ? (p2[i] as Map)['label']
                          : ''),
              ),
              'homeValue': s(
                i < p1.length && p1[i] is Map ? (p1[i] as Map)['value'] : '',
              ),
              'awayValue': s(
                i < p2.length && p2[i] is Map ? (p2[i] as Map)['value'] : '',
              ),
            },
        ];
        return {
          'runtimeType': 'matchStatsComparison',
          'homeTeam': s(json['player1Name']),
          'awayTeam': s(json['player2Name']),
          'stats': stats,
          'suggestedTemplate': 'matchStatsComparison',
        };
      case 'awardNominee':
        return {
          'runtimeType': 'topStats',
          'matchContext': s(json['awardName']),
          'stats': [
            for (final n in listOf(json['nominees']).take(3))
              if (n is Map)
                {
                  'label': s(n['playerName']),
                  'value': s(n['odds']),
                  'context': s(n['club']),
                },
          ],
          'suggestedTemplate': 'topStats',
        };
      case 'contractExpiry':
        final players = listOf(json['expiringPlayers']);
        final first = players.isNotEmpty && players.first is Map
            ? players.first as Map
            : const {};
        return {
          'runtimeType': 'transferNews',
          'playerName': s(first['playerName']),
          'action': '',
          'fromTeam': s(json['teamName']),
          'toTeam': '',
          'fee': '',
          'contractLength': s(json['seasonYear']),
          'transferType': '',
          'quote': '',
          'feeCategory': '',
          'suggestedTemplate': 'transferNews',
        };
      case 'moment':
        final target = suggested == null
            ? CardTemplate.detailedScoreboard
            : CardTemplate.fromLegacy(suggested);
        final scoreNums = RegExp(r'\d+')
            .allMatches(s(json['score']))
            .map((m) => int.tryParse(m.group(0)!) ?? 0)
            .toList();
        switch (target) {
          case CardTemplate.detailedScoreboard:
            return {
              'runtimeType': 'detailedScoreboard',
              'homeTeam': s(json['homeTeam']),
              'awayTeam': s(json['awayTeam']),
              'homeScore': scoreNums.isNotEmpty ? scoreNums[0] : 0,
              'awayScore': scoreNums.length > 1 ? scoreNums[1] : 0,
              'competition': s(json['competition']),
              'matchStatus': suggested == 'fullTime' ? 'FT' : '',
              'homeScorers': s(json['playerName']).isNotEmpty
                  ? s(json['playerName'])
                  : s(json['headline']),
              'suggestedTemplate': 'detailedScoreboard',
            };
          case CardTemplate.matchPreview:
            return {
              'runtimeType': 'matchPreview',
              'homeTeam': s(json['homeTeam']),
              'awayTeam': s(json['awayTeam']),
              'competition': s(json['competition']),
              'kickoffTime': s(json['kickoff']),
              'matchTime': s(json['kickoff']),
              'stadium': s(json['venue']),
              'suggestedTemplate': 'matchPreview',
            };
          case CardTemplate.transferNews:
            return {
              'runtimeType': 'transferNews',
              'playerName': s(json['playerName']).isNotEmpty
                  ? s(json['playerName'])
                  : s(json['headline']),
              'action': suggested == 'kitReveal' ? 'KIT REVEAL' : 'SAH',
              'fromTeam': '',
              'toTeam': s(json['awayTeam']),
              'fee': '',
              'contractLength': '',
              'suggestedTemplate': 'transferNews',
            };
          case CardTemplate.onThisDay:
            return {
              'runtimeType': 'onThisDay',
              'headline': s(json['headline']),
              'yearsAgo':
                  int.tryParse(s(json['years'])) ??
                  int.tryParse(s(json['appearances'])) ??
                  0,
              'significance': s(json['subtext']),
              'suggestedTemplate': 'onThisDay',
            };
          case CardTemplate.playerSpotlight:
            return {
              'runtimeType': 'playerSpotlight',
              'playerName': s(json['playerName']).isNotEmpty
                  ? s(json['playerName'])
                  : s(json['headline']),
              'keyQuote': s(json['nominees']),
              'suggestedTemplate': 'playerSpotlight',
            };
          case CardTemplate.headlineQuote:
            return {
              'runtimeType': 'headlineQuote',
              'headline': s(json['headline']),
              'subtext': s(json['questions']).isNotEmpty
                  ? s(json['questions'])
                  : s(json['subtext']),
              'quoteAuthor': s(json['playerName']),
              'suggestedTemplate': 'headlineQuote',
            };
          case CardTemplate.topStats:
            return {
              'runtimeType': 'topStats',
              'matchContext': s(json['headline']),
              'stats': [
                if (s(json['score']).isNotEmpty)
                  {'label': 'Goals', 'value': s(json['score']), 'context': ''},
                if (s(json['appearances']).isNotEmpty)
                  {
                    'label': 'Apps',
                    'value': s(json['appearances']),
                    'context': '',
                  },
              ],
              'suggestedTemplate': 'topStats',
            };
          case CardTemplate.freeform:
            return {
              'runtimeType': 'sparse',
              'headline': s(json['headline']),
              'subtext': s(json['subtext']),
              'suggestedTemplate': 'freeform',
            };
          default:
            return {
              'runtimeType': 'breakingNews',
              'headline': s(json['headline']),
              'subtext': s(json['subtext']),
              'suggestedTemplate': 'breakingNews',
            };
        }
      default:
        return out;
    }
  }

  // Convenience for CardBrief → sparse
  factory CardData.fromBrief({
    required String headline,
    required String subtext,
    String? microStat,
  }) {
    return CardData.sparse(
      headline: headline,
      subtext: subtext,
      microStat: microStat,
    );
  }

  // Sparse canonical accessors — all variants expose headline/subtext/microStat via switch
  String get headline {
    return switch (this) {
      PlayerSpotlight(:final playerName) => playerName,
      HeadlineQuote(:final headline) => headline,
      TopStats(:final matchContext) =>
        matchContext.isEmpty ? 'Top Stats' : matchContext,
      TransferNews(:final playerName) => playerName,
      BreakingNews(:final headline) => headline,
      MatchPreview(:final homeTeam, :final awayTeam) =>
        '$homeTeam vs $awayTeam',
      DetailedScoreboard(
        :final homeTeam,
        :final awayTeam,
        :final homeScore,
        :final awayScore,
      ) =>
        '$homeTeam $homeScore - $awayScore $awayTeam',
      OnThisDay(:final headline) => headline.isEmpty ? 'On This Day' : headline,
      StartingXI(:final teamName, :final formation) => '$teamName $formation',
      MatchStatsComparison(:final homeTeam, :final awayTeam) =>
        '$homeTeam vs $awayTeam',
      TableStandings(:final leagueName) =>
        leagueName.isEmpty ? 'League Standings' : leagueName,
      InjuryReport(:final teamName) =>
        teamName.isEmpty ? 'Injury Report' : teamName,
      SparseCard(:final headline) => headline,
    };
  }

  String get subtext {
    return switch (this) {
      PlayerSpotlight(:final keyQuote) => keyQuote,
      HeadlineQuote(:final subtext) => subtext,
      TopStats(:final stats) =>
        stats.isEmpty
            ? ''
            : stats.map((s) => '${s.label}: ${s.value}').join(' • '),
      TransferNews(:final quote) => quote,
      BreakingNews(:final subtext) => subtext,
      MatchPreview(:final competition, :final matchTime, :final stadium) =>
        '$competition • $matchTime • $stadium',
      DetailedScoreboard(:final competition, :final matchStatus) =>
        '$competition • $matchStatus',
      OnThisDay(:final significance) => significance,
      StartingXI(:final manager) => manager.isEmpty ? '' : 'Manager: $manager',
      MatchStatsComparison(:final stats) =>
        stats.isEmpty ? '' : '${stats.length} stats',
      TableStandings(:final matchday) => matchday,
      InjuryReport(:final nextMatch) => nextMatch,
      SparseCard(:final subtext) => subtext,
    };
  }

  String? get microStat {
    return switch (this) {
      PlayerSpotlight(:final keyAction) => keyAction.isEmpty ? null : keyAction,
      HeadlineQuote(:final category) => category.isEmpty ? null : category,
      TopStats() => null,
      TransferNews(:final fee) => fee.isEmpty ? null : fee,
      BreakingNews(:final label) => label,
      MatchPreview(:final homeForm) => homeForm.isEmpty ? null : homeForm,
      DetailedScoreboard(:final possession) =>
        possession.isEmpty ? null : possession,
      OnThisDay(:final yearsAgo) =>
        yearsAgo == 0 ? null : '$yearsAgo years ago',
      StartingXI(:final formation) => formation.isEmpty ? null : formation,
      MatchStatsComparison() => null,
      TableStandings(:final highlightedTeam) =>
        highlightedTeam.isEmpty ? null : highlightedTeam,
      InjuryReport(:final recoveryPercentage) =>
        recoveryPercentage.isEmpty ? null : recoveryPercentage,
      SparseCard(:final microStat) => microStat,
    };
  }

  String get title => headline;
  String get subtitle => subtext;
  bool get hasMicroStat => microStat != null && microStat!.isNotEmpty;
  bool get isEmpty => headline.isEmpty && subtext.isEmpty && !hasMicroStat;

  CardTemplate get effectiveTemplate {
    final suggested = suggestedTemplate;
    if (suggested != null) return suggested;
    return switch (this) {
      PlayerSpotlight() => CardTemplate.playerSpotlight,
      HeadlineQuote() => CardTemplate.headlineQuote,
      TopStats() => CardTemplate.topStats,
      TransferNews() => CardTemplate.transferNews,
      BreakingNews() => CardTemplate.breakingNews,
      MatchPreview() => CardTemplate.matchPreview,
      DetailedScoreboard() => CardTemplate.detailedScoreboard,
      OnThisDay() => CardTemplate.onThisDay,
      StartingXI() => CardTemplate.startingXI,
      MatchStatsComparison() => CardTemplate.matchStatsComparison,
      TableStandings() => CardTemplate.tableStandings,
      InjuryReport() => CardTemplate.injuryReport,
      SparseCard() => CardTemplate.breakingNews,
    };
  }
}

extension CardDataCopy on CardData {
  CardData copyWithHeadline(String headline) {
    return switch (this) {
      PlayerSpotlight() => (this as PlayerSpotlight).copyWith(
        playerName: headline,
      ),
      HeadlineQuote() => (this as HeadlineQuote).copyWith(headline: headline),
      BreakingNews() => (this as BreakingNews).copyWith(headline: headline),
      SparseCard() => (this as SparseCard).copyWith(headline: headline),
      _ => this,
    };
  }

  CardData adaptToTemplate(CardTemplate target) {
    if (effectiveTemplate == target) return this;
    final h = headline;
    final s = subtext;
    final m = microStat ?? '';

    // Smart context extraction from existing data if available
    String smartPlayerName = h;
    String smartClub = '';
    String smartQuote = s;
    String smartCategory = m;

    if (this is PlayerSpotlight) {
      final p = this as PlayerSpotlight;
      if (p.playerName.isNotEmpty) smartPlayerName = p.playerName;
      if (p.club.isNotEmpty) smartClub = p.club;
      if (p.keyQuote.isNotEmpty) smartQuote = p.keyQuote;
      if (p.keyAction.isNotEmpty) smartCategory = p.keyAction;
    } else if (this is TransferNews) {
      final t = this as TransferNews;
      if (t.playerName.isNotEmpty) smartPlayerName = t.playerName;
      if (t.fromTeam.isNotEmpty) smartClub = t.fromTeam;
      if (t.quote.isNotEmpty) smartQuote = t.quote;
      if (t.fee.isNotEmpty) smartCategory = t.fee;
    } else if (this is HeadlineQuote) {
      final q = this as HeadlineQuote;
      if (q.quoteAuthor.isNotEmpty) smartPlayerName = q.quoteAuthor;
      if (q.authorTitle.isNotEmpty) smartClub = q.authorTitle;
      if (q.subtext.isNotEmpty) smartQuote = q.subtext;
      if (q.category.isNotEmpty) smartCategory = q.category;
    }

    return switch (target) {
      CardTemplate.playerSpotlight =>
        this is PlayerSpotlight
            ? this
            : CardData.playerSpotlight(
                playerName: smartPlayerName,
                club: smartClub,
                keyQuote: smartQuote,
                keyAction: smartCategory,
              ),
      CardTemplate.headlineQuote =>
        this is HeadlineQuote
            ? this
            : CardData.headlineQuote(
                headline: h,
                subtext: smartQuote,
                quoteAuthor: smartPlayerName != h ? smartPlayerName : '',
                authorTitle: smartClub,
                category: smartCategory,
              ),
      CardTemplate.topStats =>
        this is TopStats ? this : CardData.topStats(matchContext: h),
      CardTemplate.transferNews =>
        this is TransferNews
            ? this
            : CardData.transferNews(
                playerName: smartPlayerName,
                fromTeam: smartClub,
                toTeam: '',
                quote: smartQuote,
                fee: smartCategory,
                action: 'TRANSFER ALERT',
              ),
      CardTemplate.breakingNews =>
        this is BreakingNews
            ? this
            : CardData.breakingNews(
                headline: h,
                subtext: s,
                label: m.isEmpty ? 'BREAKING' : m,
              ),
      CardTemplate.matchPreview =>
        this is MatchPreview
            ? this
            : CardData.matchPreview(
                homeTeam: smartClub.isNotEmpty ? smartClub : h,
                awayTeam: s.isEmpty ? 'Opponent' : s,
              ),
      CardTemplate.detailedScoreboard =>
        this is DetailedScoreboard
            ? this
            : CardData.detailedScoreboard(
                homeTeam: smartClub.isNotEmpty ? smartClub : h,
                awayTeam: s.isEmpty ? 'Opponent' : s,
              ),
      CardTemplate.onThisDay =>
        this is OnThisDay
            ? this
            : CardData.onThisDay(headline: h, significance: s),
      CardTemplate.startingXI =>
        this is StartingXI
            ? this
            : CardData.startingXI(
                teamName: smartClub.isNotEmpty ? smartClub : h,
                formation: m.isEmpty ? '4-3-3' : m,
              ),
      CardTemplate.matchStatsComparison =>
        this is MatchStatsComparison
            ? this
            : CardData.matchStatsComparison(
                homeTeam: smartClub.isNotEmpty ? smartClub : h,
                awayTeam: s.isEmpty ? 'Opponent' : s,
              ),
      CardTemplate.tableStandings =>
        this is TableStandings
            ? this
            : CardData.tableStandings(leagueName: h, matchday: s),
      CardTemplate.injuryReport =>
        this is InjuryReport
            ? this
            : CardData.injuryReport(
                teamName: smartClub.isNotEmpty ? smartClub : h,
                nextMatch: s,
              ),
      CardTemplate.freeform =>
        this is SparseCard && suggestedTemplate == CardTemplate.freeform
            ? this
            : CardData.sparse(
                headline: h,
                subtext: s,
                microStat: m.isEmpty ? null : m,
                suggestedTemplate: CardTemplate.freeform,
              ),
    };
  }
}
