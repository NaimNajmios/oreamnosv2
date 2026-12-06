// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'card_data.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_StatItem _$StatItemFromJson(Map<String, dynamic> json) => _StatItem(
  label: json['label'] as String,
  value: json['value'] as String,
  context: json['context'] as String? ?? '',
);

Map<String, dynamic> _$StatItemToJson(_StatItem instance) => <String, dynamic>{
  'label': instance.label,
  'value': instance.value,
  'context': instance.context,
};

_ComparisonStat _$ComparisonStatFromJson(Map<String, dynamic> json) =>
    _ComparisonStat(
      label: json['label'] as String,
      homeValue: json['homeValue'] as String,
      awayValue: json['awayValue'] as String,
    );

Map<String, dynamic> _$ComparisonStatToJson(_ComparisonStat instance) =>
    <String, dynamic>{
      'label': instance.label,
      'homeValue': instance.homeValue,
      'awayValue': instance.awayValue,
    };

_LineupPlayer _$LineupPlayerFromJson(Map<String, dynamic> json) =>
    _LineupPlayer(
      number: json['number'] as String,
      name: json['name'] as String,
    );

Map<String, dynamic> _$LineupPlayerToJson(_LineupPlayer instance) =>
    <String, dynamic>{'number': instance.number, 'name': instance.name};

_TableRow _$TableRowFromJson(Map<String, dynamic> json) => _TableRow(
  position: (json['position'] as num).toInt(),
  teamName: json['teamName'] as String,
  played: (json['played'] as num).toInt(),
  won: (json['won'] as num).toInt(),
  drawn: (json['drawn'] as num).toInt(),
  lost: (json['lost'] as num).toInt(),
  points: (json['points'] as num).toInt(),
  form: json['form'] as String? ?? '',
);

Map<String, dynamic> _$TableRowToJson(_TableRow instance) => <String, dynamic>{
  'position': instance.position,
  'teamName': instance.teamName,
  'played': instance.played,
  'won': instance.won,
  'drawn': instance.drawn,
  'lost': instance.lost,
  'points': instance.points,
  'form': instance.form,
};

_InjuryItem _$InjuryItemFromJson(Map<String, dynamic> json) => _InjuryItem(
  playerName: json['playerName'] as String,
  injury: json['injury'] as String,
  status: json['status'] as String,
  position: json['position'] as String? ?? '',
  recoveryPercentage: json['recoveryPercentage'] as String? ?? '',
  isLongTerm: json['isLongTerm'] as bool? ?? false,
  surgeryRequired: json['surgeryRequired'] as bool? ?? false,
);

Map<String, dynamic> _$InjuryItemToJson(_InjuryItem instance) =>
    <String, dynamic>{
      'playerName': instance.playerName,
      'injury': instance.injury,
      'status': instance.status,
      'position': instance.position,
      'recoveryPercentage': instance.recoveryPercentage,
      'isLongTerm': instance.isLongTerm,
      'surgeryRequired': instance.surgeryRequired,
    };

_ContractPlayer _$ContractPlayerFromJson(Map<String, dynamic> json) =>
    _ContractPlayer(
      playerName: json['playerName'] as String,
      position: json['position'] as String,
      expiresIn: json['expiresIn'] as String,
      marketValue: json['marketValue'] as String? ?? '',
      status: json['status'] as String? ?? '',
      wage: json['wage'] as String? ?? '',
      askingPrice: json['askingPrice'] as String? ?? '',
      interestLevel: json['interestLevel'] as String? ?? '',
      negotiationProgress: json['negotiationProgress'] as String? ?? '',
      previousClub: json['previousClub'] as String? ?? '',
    );

Map<String, dynamic> _$ContractPlayerToJson(_ContractPlayer instance) =>
    <String, dynamic>{
      'playerName': instance.playerName,
      'position': instance.position,
      'expiresIn': instance.expiresIn,
      'marketValue': instance.marketValue,
      'status': instance.status,
      'wage': instance.wage,
      'askingPrice': instance.askingPrice,
      'interestLevel': instance.interestLevel,
      'negotiationProgress': instance.negotiationProgress,
      'previousClub': instance.previousClub,
    };

_NomineeItem _$NomineeItemFromJson(Map<String, dynamic> json) => _NomineeItem(
  playerName: json['playerName'] as String,
  club: json['club'] as String,
  achievement: json['achievement'] as String,
  odds: json['odds'] as String? ?? '',
  isFavorite: json['isFavorite'] as bool? ?? false,
  previousWinner: json['previousWinner'] as bool? ?? false,
  votes: json['votes'] as String? ?? '',
);

Map<String, dynamic> _$NomineeItemToJson(_NomineeItem instance) =>
    <String, dynamic>{
      'playerName': instance.playerName,
      'club': instance.club,
      'achievement': instance.achievement,
      'odds': instance.odds,
      'isFavorite': instance.isFavorite,
      'previousWinner': instance.previousWinner,
      'votes': instance.votes,
    };

PlayerSpotlight _$PlayerSpotlightFromJson(Map<String, dynamic> json) =>
    PlayerSpotlight(
      playerName: json['playerName'] as String,
      club: json['club'] as String? ?? '',
      position: json['position'] as String? ?? '',
      rating: (json['rating'] as num?)?.toDouble() ?? 0.0,
      goals: (json['goals'] as num?)?.toInt() ?? 0,
      assists: (json['assists'] as num?)?.toInt() ?? 0,
      minutesPlayed: (json['minutesPlayed'] as num?)?.toInt() ?? 0,
      keyAction: json['keyAction'] as String? ?? '',
      keyQuote: json['keyQuote'] as String? ?? '',
      nationality: json['nationality'] as String? ?? '',
      appearances: (json['appearances'] as num?)?.toInt() ?? 0,
      cleanSheets: (json['cleanSheets'] as num?)?.toInt() ?? 0,
      passes: (json['passes'] as num?)?.toInt() ?? 0,
      tackles: (json['tackles'] as num?)?.toInt() ?? 0,
      suggestedTemplate: $enumDecodeNullable(
        _$CardTemplateEnumMap,
        json['suggestedTemplate'],
      ),
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$PlayerSpotlightToJson(PlayerSpotlight instance) =>
    <String, dynamic>{
      'playerName': instance.playerName,
      'club': instance.club,
      'position': instance.position,
      'rating': instance.rating,
      'goals': instance.goals,
      'assists': instance.assists,
      'minutesPlayed': instance.minutesPlayed,
      'keyAction': instance.keyAction,
      'keyQuote': instance.keyQuote,
      'nationality': instance.nationality,
      'appearances': instance.appearances,
      'cleanSheets': instance.cleanSheets,
      'passes': instance.passes,
      'tackles': instance.tackles,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

const _$CardTemplateEnumMap = {
  CardTemplate.playerSpotlight: 'playerSpotlight',
  CardTemplate.headlineQuote: 'headlineQuote',
  CardTemplate.topStats: 'topStats',
  CardTemplate.transferNews: 'transferNews',
  CardTemplate.breakingNews: 'breakingNews',
  CardTemplate.matchPreview: 'matchPreview',
  CardTemplate.detailedScoreboard: 'detailedScoreboard',
  CardTemplate.onThisDay: 'onThisDay',
  CardTemplate.startingXI: 'startingXI',
  CardTemplate.matchStatsComparison: 'matchStatsComparison',
  CardTemplate.socialPost: 'socialPost',
  CardTemplate.rivalry: 'rivalry',
  CardTemplate.tableStandings: 'tableStandings',
  CardTemplate.injuryReport: 'injuryReport',
  CardTemplate.contractExpiry: 'contractExpiry',
  CardTemplate.awardNominee: 'awardNominee',
  CardTemplate.goal: 'goal',
  CardTemplate.fullTime: 'fullTime',
  CardTemplate.nextUp: 'nextUp',
  CardTemplate.substitution: 'substitution',
  CardTemplate.kitReveal: 'kitReveal',
  CardTemplate.signing: 'signing',
  CardTemplate.birthday: 'birthday',
  CardTemplate.milestone: 'milestone',
  CardTemplate.playerOfTheMatch: 'playerOfTheMatch',
  CardTemplate.profileQA: 'profileQA',
  CardTemplate.seasonReview: 'seasonReview',
  CardTemplate.statsDashboard: 'statsDashboard',
  CardTemplate.freeform: 'freeform',
};

HeadlineQuote _$HeadlineQuoteFromJson(Map<String, dynamic> json) =>
    HeadlineQuote(
      headline: json['headline'] as String,
      subtext: json['subtext'] as String,
      quoteAuthor: json['quoteAuthor'] as String? ?? '',
      authorTitle: json['authorTitle'] as String? ?? '',
      category: json['category'] as String? ?? '',
      relatedTeams: json['relatedTeams'] as String? ?? '',
      suggestedTemplate: $enumDecodeNullable(
        _$CardTemplateEnumMap,
        json['suggestedTemplate'],
      ),
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$HeadlineQuoteToJson(HeadlineQuote instance) =>
    <String, dynamic>{
      'headline': instance.headline,
      'subtext': instance.subtext,
      'quoteAuthor': instance.quoteAuthor,
      'authorTitle': instance.authorTitle,
      'category': instance.category,
      'relatedTeams': instance.relatedTeams,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

TopStats _$TopStatsFromJson(Map<String, dynamic> json) => TopStats(
  matchContext: json['matchContext'] as String? ?? '',
  stats:
      (json['stats'] as List<dynamic>?)
          ?.map((e) => StatItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$TopStatsToJson(TopStats instance) => <String, dynamic>{
  'matchContext': instance.matchContext,
  'stats': instance.stats,
  'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
  'runtimeType': instance.$type,
};

TransferNews _$TransferNewsFromJson(Map<String, dynamic> json) => TransferNews(
  playerName: json['playerName'] as String,
  action: json['action'] as String? ?? '',
  fromTeam: json['fromTeam'] as String? ?? '',
  toTeam: json['toTeam'] as String? ?? '',
  fee: json['fee'] as String? ?? '',
  contractLength: json['contractLength'] as String? ?? '',
  transferType: json['transferType'] as String? ?? '',
  quote: json['quote'] as String? ?? '',
  feeCategory: json['feeCategory'] as String? ?? '',
  medicalCompleted: json['medicalCompleted'] as bool? ?? false,
  workPermit: json['workPermit'] as bool? ?? false,
  agentName: json['agentName'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$TransferNewsToJson(TransferNews instance) =>
    <String, dynamic>{
      'playerName': instance.playerName,
      'action': instance.action,
      'fromTeam': instance.fromTeam,
      'toTeam': instance.toTeam,
      'fee': instance.fee,
      'contractLength': instance.contractLength,
      'transferType': instance.transferType,
      'quote': instance.quote,
      'feeCategory': instance.feeCategory,
      'medicalCompleted': instance.medicalCompleted,
      'workPermit': instance.workPermit,
      'agentName': instance.agentName,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

BreakingNews _$BreakingNewsFromJson(Map<String, dynamic> json) => BreakingNews(
  label: json['label'] as String? ?? '🚨 BREAKING',
  headline: json['headline'] as String,
  subtext: json['subtext'] as String? ?? '',
  impactRating: (json['impactRating'] as num?)?.toInt() ?? 3,
  relatedTeams: json['relatedTeams'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$BreakingNewsToJson(BreakingNews instance) =>
    <String, dynamic>{
      'label': instance.label,
      'headline': instance.headline,
      'subtext': instance.subtext,
      'impactRating': instance.impactRating,
      'relatedTeams': instance.relatedTeams,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

MatchPreview _$MatchPreviewFromJson(Map<String, dynamic> json) => MatchPreview(
  competition: json['competition'] as String? ?? '',
  homeTeam: json['homeTeam'] as String,
  awayTeam: json['awayTeam'] as String,
  homeForm: json['homeForm'] as String? ?? '',
  awayForm: json['awayForm'] as String? ?? '',
  matchTime: json['matchTime'] as String? ?? '',
  stadium: json['stadium'] as String? ?? '',
  referee: json['referee'] as String? ?? '',
  tvChannel: json['tvChannel'] as String? ?? '',
  kickoffTime: json['kickoffTime'] as String? ?? '',
  weather: json['weather'] as String? ?? '',
  capacity: json['capacity'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$MatchPreviewToJson(MatchPreview instance) =>
    <String, dynamic>{
      'competition': instance.competition,
      'homeTeam': instance.homeTeam,
      'awayTeam': instance.awayTeam,
      'homeForm': instance.homeForm,
      'awayForm': instance.awayForm,
      'matchTime': instance.matchTime,
      'stadium': instance.stadium,
      'referee': instance.referee,
      'tvChannel': instance.tvChannel,
      'kickoffTime': instance.kickoffTime,
      'weather': instance.weather,
      'capacity': instance.capacity,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

DetailedScoreboard _$DetailedScoreboardFromJson(Map<String, dynamic> json) =>
    DetailedScoreboard(
      homeTeam: json['homeTeam'] as String,
      awayTeam: json['awayTeam'] as String,
      homeScore: (json['homeScore'] as num?)?.toInt() ?? 0,
      awayScore: (json['awayScore'] as num?)?.toInt() ?? 0,
      homeScorers: json['homeScorers'] as String? ?? '',
      awayScorers: json['awayScorers'] as String? ?? '',
      possession: json['possession'] as String? ?? '',
      shotsOnTarget: json['shotsOnTarget'] as String? ?? '',
      competition: json['competition'] as String? ?? '',
      matchStatus: json['matchStatus'] as String? ?? '',
      corners: json['corners'] as String? ?? '',
      fouls: json['fouls'] as String? ?? '',
      yellowCards: json['yellowCards'] as String? ?? '',
      redCards: json['redCards'] as String? ?? '',
      attendance: json['attendance'] as String? ?? '',
      referee: json['referee'] as String? ?? '',
      penaltyShootout: json['penaltyShootout'] as String? ?? '',
      assistProviders: json['assistProviders'] as String? ?? '',
      suggestedTemplate: $enumDecodeNullable(
        _$CardTemplateEnumMap,
        json['suggestedTemplate'],
      ),
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$DetailedScoreboardToJson(DetailedScoreboard instance) =>
    <String, dynamic>{
      'homeTeam': instance.homeTeam,
      'awayTeam': instance.awayTeam,
      'homeScore': instance.homeScore,
      'awayScore': instance.awayScore,
      'homeScorers': instance.homeScorers,
      'awayScorers': instance.awayScorers,
      'possession': instance.possession,
      'shotsOnTarget': instance.shotsOnTarget,
      'competition': instance.competition,
      'matchStatus': instance.matchStatus,
      'corners': instance.corners,
      'fouls': instance.fouls,
      'yellowCards': instance.yellowCards,
      'redCards': instance.redCards,
      'attendance': instance.attendance,
      'referee': instance.referee,
      'penaltyShootout': instance.penaltyShootout,
      'assistProviders': instance.assistProviders,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

OnThisDay _$OnThisDayFromJson(Map<String, dynamic> json) => OnThisDay(
  dateLabel: json['dateLabel'] as String? ?? '',
  yearsAgo: (json['yearsAgo'] as num?)?.toInt() ?? 0,
  competition: json['competition'] as String? ?? '',
  headline: json['headline'] as String? ?? '',
  keyStats:
      (json['keyStats'] as List<dynamic>?)
          ?.map((e) => StatItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  venue: json['venue'] as String? ?? '',
  attendance: json['attendance'] as String? ?? '',
  result: json['result'] as String? ?? '',
  significance: json['significance'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$OnThisDayToJson(OnThisDay instance) => <String, dynamic>{
  'dateLabel': instance.dateLabel,
  'yearsAgo': instance.yearsAgo,
  'competition': instance.competition,
  'headline': instance.headline,
  'keyStats': instance.keyStats,
  'venue': instance.venue,
  'attendance': instance.attendance,
  'result': instance.result,
  'significance': instance.significance,
  'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
  'runtimeType': instance.$type,
};

StartingXI _$StartingXIFromJson(Map<String, dynamic> json) => StartingXI(
  teamName: json['teamName'] as String? ?? '',
  formation: json['formation'] as String? ?? '',
  starters:
      (json['starters'] as List<dynamic>?)
          ?.map((e) => LineupPlayer.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  subs:
      (json['subs'] as List<dynamic>?)
          ?.map((e) => LineupPlayer.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  manager: json['manager'] as String? ?? '',
  averageAge: json['averageAge'] as String? ?? '',
  keyAbsences: json['keyAbsences'] as String? ?? '',
  captain: json['captain'] as String? ?? '',
  viceCaptain: json['viceCaptain'] as String? ?? '',
  tactics: json['tactics'] as String? ?? '',
  injuredPlayers: json['injuredPlayers'] as String? ?? '',
  suspendedPlayers: json['suspendedPlayers'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$StartingXIToJson(StartingXI instance) =>
    <String, dynamic>{
      'teamName': instance.teamName,
      'formation': instance.formation,
      'starters': instance.starters,
      'subs': instance.subs,
      'manager': instance.manager,
      'averageAge': instance.averageAge,
      'keyAbsences': instance.keyAbsences,
      'captain': instance.captain,
      'viceCaptain': instance.viceCaptain,
      'tactics': instance.tactics,
      'injuredPlayers': instance.injuredPlayers,
      'suspendedPlayers': instance.suspendedPlayers,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

MatchStatsComparison _$MatchStatsComparisonFromJson(
  Map<String, dynamic> json,
) => MatchStatsComparison(
  homeTeam: json['homeTeam'] as String? ?? '',
  awayTeam: json['awayTeam'] as String? ?? '',
  stats:
      (json['stats'] as List<dynamic>?)
          ?.map((e) => ComparisonStat.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$MatchStatsComparisonToJson(
  MatchStatsComparison instance,
) => <String, dynamic>{
  'homeTeam': instance.homeTeam,
  'awayTeam': instance.awayTeam,
  'stats': instance.stats,
  'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
  'runtimeType': instance.$type,
};

SocialPost _$SocialPostFromJson(Map<String, dynamic> json) => SocialPost(
  handle: json['handle'] as String? ?? '',
  name: json['name'] as String? ?? '',
  content: json['content'] as String? ?? '',
  timestamp: json['timestamp'] as String? ?? '',
  metrics: json['metrics'] as String? ?? '',
  verified: json['verified'] as bool? ?? false,
  followers: json['followers'] as String? ?? '',
  shares: json['shares'] as String? ?? '',
  bookmarks: json['bookmarks'] as String? ?? '',
  mediaType: json['mediaType'] as String? ?? '',
  isEdited: json['isEdited'] as bool? ?? false,
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$SocialPostToJson(SocialPost instance) =>
    <String, dynamic>{
      'handle': instance.handle,
      'name': instance.name,
      'content': instance.content,
      'timestamp': instance.timestamp,
      'metrics': instance.metrics,
      'verified': instance.verified,
      'followers': instance.followers,
      'shares': instance.shares,
      'bookmarks': instance.bookmarks,
      'mediaType': instance.mediaType,
      'isEdited': instance.isEdited,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

Rivalry _$RivalryFromJson(Map<String, dynamic> json) => Rivalry(
  player1Name: json['player1Name'] as String? ?? '',
  player2Name: json['player2Name'] as String? ?? '',
  matchContext: json['matchContext'] as String? ?? '',
  player1Stats:
      (json['player1Stats'] as List<dynamic>?)
          ?.map((e) => StatItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  player2Stats:
      (json['player2Stats'] as List<dynamic>?)
          ?.map((e) => StatItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  headToHead: json['headToHead'] as String? ?? '',
  verdict: json['verdict'] as String? ?? '',
  compareType: json['compareType'] as String? ?? '',
  totalMatches: json['totalMatches'] as String? ?? '',
  draws: json['draws'] as String? ?? '',
  player1Trophies: json['player1Trophies'] as String? ?? '',
  player2Trophies: json['player2Trophies'] as String? ?? '',
  predictionConfidence: json['predictionConfidence'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$RivalryToJson(Rivalry instance) => <String, dynamic>{
  'player1Name': instance.player1Name,
  'player2Name': instance.player2Name,
  'matchContext': instance.matchContext,
  'player1Stats': instance.player1Stats,
  'player2Stats': instance.player2Stats,
  'headToHead': instance.headToHead,
  'verdict': instance.verdict,
  'compareType': instance.compareType,
  'totalMatches': instance.totalMatches,
  'draws': instance.draws,
  'player1Trophies': instance.player1Trophies,
  'player2Trophies': instance.player2Trophies,
  'predictionConfidence': instance.predictionConfidence,
  'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
  'runtimeType': instance.$type,
};

TableStandings _$TableStandingsFromJson(Map<String, dynamic> json) =>
    TableStandings(
      leagueName: json['leagueName'] as String? ?? '',
      matchday: json['matchday'] as String? ?? '',
      standings:
          (json['standings'] as List<dynamic>?)
              ?.map((e) => TableRow.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      highlightedTeam: json['highlightedTeam'] as String? ?? '',
      promotionZone: (json['promotionZone'] as num?)?.toInt() ?? 4,
      relegationZone: (json['relegationZone'] as num?)?.toInt() ?? 18,
      gamesInHand: json['gamesInHand'] as String? ?? '',
      pointsBehindLeader: json['pointsBehindLeader'] as String? ?? '',
      topScorer: json['topScorer'] as String? ?? '',
      topAssists: json['topAssists'] as String? ?? '',
      suggestedTemplate: $enumDecodeNullable(
        _$CardTemplateEnumMap,
        json['suggestedTemplate'],
      ),
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$TableStandingsToJson(TableStandings instance) =>
    <String, dynamic>{
      'leagueName': instance.leagueName,
      'matchday': instance.matchday,
      'standings': instance.standings,
      'highlightedTeam': instance.highlightedTeam,
      'promotionZone': instance.promotionZone,
      'relegationZone': instance.relegationZone,
      'gamesInHand': instance.gamesInHand,
      'pointsBehindLeader': instance.pointsBehindLeader,
      'topScorer': instance.topScorer,
      'topAssists': instance.topAssists,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

InjuryReport _$InjuryReportFromJson(Map<String, dynamic> json) => InjuryReport(
  teamName: json['teamName'] as String? ?? '',
  reportDate: json['reportDate'] as String? ?? '',
  injuries:
      (json['injuries'] as List<dynamic>?)
          ?.map((e) => InjuryItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  doubtfits:
      (json['doubtfits'] as List<dynamic>?)
          ?.map((e) => InjuryItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  returns:
      (json['returns'] as List<dynamic>?)
          ?.map((e) => InjuryItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  nextMatch: json['nextMatch'] as String? ?? '',
  recoveryPercentage: json['recoveryPercentage'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$InjuryReportToJson(InjuryReport instance) =>
    <String, dynamic>{
      'teamName': instance.teamName,
      'reportDate': instance.reportDate,
      'injuries': instance.injuries,
      'doubtfits': instance.doubtfits,
      'returns': instance.returns,
      'nextMatch': instance.nextMatch,
      'recoveryPercentage': instance.recoveryPercentage,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

ContractExpiry _$ContractExpiryFromJson(Map<String, dynamic> json) =>
    ContractExpiry(
      teamName: json['teamName'] as String? ?? '',
      seasonYear: json['seasonYear'] as String? ?? '',
      expiringPlayers:
          (json['expiringPlayers'] as List<dynamic>?)
              ?.map((e) => ContractPlayer.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      renewals:
          (json['renewals'] as List<dynamic>?)
              ?.map((e) => ContractPlayer.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      wage: json['wage'] as String? ?? '',
      askingPrice: json['askingPrice'] as String? ?? '',
      interestLevel: json['interestLevel'] as String? ?? '',
      suggestedTemplate: $enumDecodeNullable(
        _$CardTemplateEnumMap,
        json['suggestedTemplate'],
      ),
      $type: json['runtimeType'] as String?,
    );

Map<String, dynamic> _$ContractExpiryToJson(ContractExpiry instance) =>
    <String, dynamic>{
      'teamName': instance.teamName,
      'seasonYear': instance.seasonYear,
      'expiringPlayers': instance.expiringPlayers,
      'renewals': instance.renewals,
      'wage': instance.wage,
      'askingPrice': instance.askingPrice,
      'interestLevel': instance.interestLevel,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

AwardNominee _$AwardNomineeFromJson(Map<String, dynamic> json) => AwardNominee(
  awardName: json['awardName'] as String? ?? '',
  category: json['category'] as String? ?? '',
  nominees:
      (json['nominees'] as List<dynamic>?)
          ?.map((e) => NomineeItem.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
  ceremonyDate: json['ceremonyDate'] as String? ?? '',
  currentFavorite: json['currentFavorite'] as String? ?? '',
  votingDeadline: json['votingDeadline'] as String? ?? '',
  votingMethod: json['votingMethod'] as String? ?? '',
  totalNominees: (json['totalNominees'] as num?)?.toInt() ?? 0,
  venue: json['venue'] as String? ?? '',
  host: json['host'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$AwardNomineeToJson(AwardNominee instance) =>
    <String, dynamic>{
      'awardName': instance.awardName,
      'category': instance.category,
      'nominees': instance.nominees,
      'ceremonyDate': instance.ceremonyDate,
      'currentFavorite': instance.currentFavorite,
      'votingDeadline': instance.votingDeadline,
      'votingMethod': instance.votingMethod,
      'totalNominees': instance.totalNominees,
      'venue': instance.venue,
      'host': instance.host,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };

Moment _$MomentFromJson(Map<String, dynamic> json) => Moment(
  headline: json['headline'] as String? ?? '',
  subtext: json['subtext'] as String? ?? '',
  minute: json['minute'] as String? ?? '',
  score: json['score'] as String? ?? '',
  playerName: json['playerName'] as String? ?? '',
  homeTeam: json['homeTeam'] as String? ?? '',
  awayTeam: json['awayTeam'] as String? ?? '',
  venue: json['venue'] as String? ?? '',
  competition: json['competition'] as String? ?? '',
  kickoff: json['kickoff'] as String? ?? '',
  playersOut: json['playersOut'] as String? ?? '',
  playersIn: json['playersIn'] as String? ?? '',
  kit: json['kit'] as String? ?? '',
  appearances: json['appearances'] as String? ?? '',
  years: json['years'] as String? ?? '',
  nominees: json['nominees'] as String? ?? '',
  questions: json['questions'] as String? ?? '',
  result: json['result'] as String? ?? '',
  metrics: json['metrics'] as String? ?? '',
  positions: json['positions'] as String? ?? '',
  xg: json['xg'] as String? ?? '',
  shots: json['shots'] as String? ?? '',
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$MomentToJson(Moment instance) => <String, dynamic>{
  'headline': instance.headline,
  'subtext': instance.subtext,
  'minute': instance.minute,
  'score': instance.score,
  'playerName': instance.playerName,
  'homeTeam': instance.homeTeam,
  'awayTeam': instance.awayTeam,
  'venue': instance.venue,
  'competition': instance.competition,
  'kickoff': instance.kickoff,
  'playersOut': instance.playersOut,
  'playersIn': instance.playersIn,
  'kit': instance.kit,
  'appearances': instance.appearances,
  'years': instance.years,
  'nominees': instance.nominees,
  'questions': instance.questions,
  'result': instance.result,
  'metrics': instance.metrics,
  'positions': instance.positions,
  'xg': instance.xg,
  'shots': instance.shots,
  'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
  'runtimeType': instance.$type,
};

SparseCard _$SparseCardFromJson(Map<String, dynamic> json) => SparseCard(
  headline: json['headline'] as String? ?? '',
  subtext: json['subtext'] as String? ?? '',
  microStat: json['microStat'] as String?,
  suggestedTemplate: $enumDecodeNullable(
    _$CardTemplateEnumMap,
    json['suggestedTemplate'],
  ),
  $type: json['runtimeType'] as String?,
);

Map<String, dynamic> _$SparseCardToJson(SparseCard instance) =>
    <String, dynamic>{
      'headline': instance.headline,
      'subtext': instance.subtext,
      'microStat': instance.microStat,
      'suggestedTemplate': _$CardTemplateEnumMap[instance.suggestedTemplate],
      'runtimeType': instance.$type,
    };
