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
abstract class ContractPlayer with _$ContractPlayer {
  const factory ContractPlayer({
    required String playerName,
    required String position,
    required String expiresIn,
    @Default('') String marketValue,
    @Default('') String status,
    @Default('') String wage,
    @Default('') String askingPrice,
    @Default('') String interestLevel,
    @Default('') String negotiationProgress,
    @Default('') String previousClub,
  }) = _ContractPlayer;
  factory ContractPlayer.fromJson(Map<String, dynamic> json) =>
      _$ContractPlayerFromJson(json);
}

@freezed
abstract class NomineeItem with _$NomineeItem {
  const factory NomineeItem({
    required String playerName,
    required String club,
    required String achievement,
    @Default('') String odds,
    @Default(false) bool isFavorite,
    @Default(false) bool previousWinner,
    @Default('') String votes,
  }) = _NomineeItem;
  factory NomineeItem.fromJson(Map<String, dynamic> json) =>
      _$NomineeItemFromJson(json);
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

  const factory CardData.socialPost({
    @Default('') String handle,
    @Default('') String name,
    @Default('') String content,
    @Default('') String timestamp,
    @Default('') String metrics,
    @Default(false) bool verified,
    @Default('') String followers,
    @Default('') String shares,
    @Default('') String bookmarks,
    @Default('') String mediaType,
    @Default(false) bool isEdited,
    CardTemplate? suggestedTemplate,
  }) = SocialPost;

  const factory CardData.rivalry({
    @Default('') String player1Name,
    @Default('') String player2Name,
    @Default('') String matchContext,
    @Default([]) List<StatItem> player1Stats,
    @Default([]) List<StatItem> player2Stats,
    @Default('') String headToHead,
    @Default('') String verdict,
    @Default('') String compareType,
    @Default('') String totalMatches,
    @Default('') String draws,
    @Default('') String player1Trophies,
    @Default('') String player2Trophies,
    @Default('') String predictionConfidence,
    CardTemplate? suggestedTemplate,
  }) = Rivalry;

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

  const factory CardData.contractExpiry({
    @Default('') String teamName,
    @Default('') String seasonYear,
    @Default([]) List<ContractPlayer> expiringPlayers,
    @Default([]) List<ContractPlayer> renewals,
    @Default('') String wage,
    @Default('') String askingPrice,
    @Default('') String interestLevel,
    CardTemplate? suggestedTemplate,
  }) = ContractExpiry;

  const factory CardData.awardNominee({
    @Default('') String awardName,
    @Default('') String category,
    @Default([]) List<NomineeItem> nominees,
    @Default('') String ceremonyDate,
    @Default('') String currentFavorite,
    @Default('') String votingDeadline,
    @Default('') String votingMethod,
    @Default(0) int totalNominees,
    @Default('') String venue,
    @Default('') String host,
    CardTemplate? suggestedTemplate,
  }) = AwardNominee;

  // Shared data shape for the moment family (goal, full time, next up,
  // substitution). One union member keeps the extraction slice manageable.
  const factory CardData.moment({
    @Default('') String headline,
    @Default('') String subtext,
    @Default('') String minute,
    @Default('') String score,
    @Default('') String playerName,
    @Default('') String homeTeam,
    @Default('') String awayTeam,
    @Default('') String venue,
    @Default('') String competition,
    @Default('') String kickoff,
    @Default('') String playersOut,
    @Default('') String playersIn,
    @Default('') String kit,
    @Default('') String appearances,
    @Default('') String years,
    @Default('') String nominees,
    @Default('') String questions,
    @Default('') String result,
    @Default('') String metrics,
    @Default('') String positions,
    @Default('') String xg,
    @Default('') String shots,
    CardTemplate? suggestedTemplate,
  }) = Moment;

  // Sparse lightweight fallback — used when LLM returns old generic schema
  const factory CardData.sparse({
    @Default('') String headline,
    @Default('') String subtext,
    String? microStat,
    CardTemplate? suggestedTemplate,
  }) = SparseCard;

  factory CardData.fromJson(Map<String, dynamic> json) =>
      _$CardDataFromJson(json);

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
      SocialPost(:final content) =>
        content.isEmpty ? 'Social Post' : content.split('\n').first,
      Rivalry(:final player1Name, :final player2Name) =>
        '$player1Name vs $player2Name',
      TableStandings(:final leagueName) =>
        leagueName.isEmpty ? 'League Standings' : leagueName,
      InjuryReport(:final teamName) =>
        teamName.isEmpty ? 'Injury Report' : teamName,
      ContractExpiry(:final teamName) =>
        teamName.isEmpty ? 'Expiring Contracts' : teamName,
      AwardNominee(:final awardName) =>
        awardName.isEmpty ? 'Award Nominees' : awardName,
      Moment(:final headline) => headline,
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
      SocialPost(:final metrics) => metrics,
      Rivalry(:final verdict) => verdict,
      TableStandings(:final matchday) => matchday,
      InjuryReport(:final nextMatch) => nextMatch,
      ContractExpiry(:final seasonYear) => seasonYear,
      AwardNominee(:final category) => category,
      Moment(:final subtext) => subtext,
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
      SocialPost(:final handle) => handle.isEmpty ? null : handle,
      Rivalry(:final headToHead) => headToHead.isEmpty ? null : headToHead,
      TableStandings(:final highlightedTeam) =>
        highlightedTeam.isEmpty ? null : highlightedTeam,
      InjuryReport(:final recoveryPercentage) =>
        recoveryPercentage.isEmpty ? null : recoveryPercentage,
      ContractExpiry(:final wage) => wage.isEmpty ? null : wage,
      AwardNominee(:final currentFavorite) =>
        currentFavorite.isEmpty ? null : currentFavorite,
      Moment(:final minute) => minute.isEmpty ? null : minute,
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
      SocialPost() => CardTemplate.socialPost,
      Rivalry() => CardTemplate.rivalry,
      TableStandings() => CardTemplate.tableStandings,
      InjuryReport() => CardTemplate.injuryReport,
      ContractExpiry() => CardTemplate.contractExpiry,
      AwardNominee() => CardTemplate.awardNominee,
      Moment() => CardTemplate.goal,
      SparseCard() => CardTemplate.socialPost,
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
      CardTemplate.socialPost =>
        this is SocialPost
            ? this
            : CardData.socialPost(
                content: s.isNotEmpty ? '$h\n\n$s' : h,
                metrics: s,
                handle: m,
              ),
      CardTemplate.rivalry =>
        this is Rivalry
            ? this
            : CardData.rivalry(
                player1Name: smartPlayerName,
                player2Name: s.isEmpty ? 'Rival' : s,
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
      CardTemplate.contractExpiry =>
        this is ContractExpiry
            ? this
            : CardData.contractExpiry(
                teamName: smartClub.isNotEmpty ? smartClub : h,
                seasonYear: s,
              ),
      CardTemplate.awardNominee =>
        this is AwardNominee
            ? this
            : CardData.awardNominee(awardName: h, category: s),
      CardTemplate.goal ||
      CardTemplate.fullTime ||
      CardTemplate.nextUp ||
      CardTemplate.substitution ||
      CardTemplate.kitReveal ||
      CardTemplate.signing ||
      CardTemplate.birthday ||
      CardTemplate.milestone ||
      CardTemplate.playerOfTheMatch ||
      CardTemplate.profileQA ||
      CardTemplate.seasonReview ||
      CardTemplate.statsDashboard =>
        // Lossless within the Moment family: every field (score, players,
        // metrics, xg, …) survives a template switch; only the intent
        // changes. Previously this rebuilt a Moment from headline/subtext
        // alone, silently dropping structured fields.
        this is Moment
            ? (this as Moment).copyWith(suggestedTemplate: target)
            : CardData.moment(
                headline: h,
                subtext: s,
                minute: m.isEmpty ? '' : m,
                suggestedTemplate: target,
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
