import 'package:flutter/material.dart';

enum CardTemplate {
  playerSpotlight('Player Spotlight', 'Player performance highlight', [
    Color(0xFF0B0B0F),
    Color(0xFF1B2A6B),
  ]),
  headlineQuote('Headline Quote', 'Key quote or headline', [
    Color(0xFF0B0B0F),
    Color(0xFF0E4F45),
  ]),
  topStats('Top 3 Statistics', 'Statistical comparison', [
    Color(0xFF0B0B0F),
    Color(0xFF3B1B6B),
  ]),
  transferNews('Transfer News', 'Transfers & rumors', [
    Color(0xFF0B0B0F),
    Color(0xFF6B1B1B),
  ]),
  breakingNews('Breaking News', 'Urgent / breaking news', [
    Color(0xFF0B0B0F),
    Color(0xFF5C1230),
  ]),
  matchPreview('Match Preview', 'Upcoming fixture', [
    Color(0xFF0B0B0F),
    Color(0xFF123A6B),
  ]),
  detailedScoreboard('Detailed Scoreboard', 'Full scoreboard stats', [
    Color(0xFF0B0B0F),
    Color(0xFF14491E),
  ]),
  onThisDay('On This Day', 'Anniversary moment', [
    Color(0xFF0B0B0F),
    Color(0xFF3E2A22),
  ]),
  startingXI('Starting XI', 'Team lineup display', [
    Color(0xFF0B0B0F),
    Color(0xFF1F2B30),
  ]),
  matchStatsComparison('Match Stats Comparison', 'Side-by-side stats', [
    Color(0xFF0B0B0F),
    Color(0xFF0E3D5C),
  ]),
  tableStandings('League Standings', 'League table', [
    Color(0xFF0B0B0F),
    Color(0xFF0A3A42),
  ]),
  injuryReport('Injury Report', 'Injury update', [
    Color(0xFF0B0B0F),
    Color(0xFF6B2410),
  ]),
  freeform('Freeform', 'Draggable text elements', [
    Color(0xFF0B0B0F),
    Color(0xFF1F2B30),
  ]);

  const CardTemplate(this.displayName, this.description, this.previewGradient);

  final String displayName;
  final String description;
  final List<Color> previewGradient;

  static const List<CardTemplate> all = [
    playerSpotlight,
    headlineQuote,
    topStats,
    transferNews,
    breakingNews,
    matchPreview,
    detailedScoreboard,
    onThisDay,
    startingXI,
    matchStatsComparison,
    tableStandings,
    injuryReport,
    freeform,
  ];

  // Template intent values used in CardPromptManager (CRITICAL RULE 4)
  String get templateIntent {
    switch (this) {
      case playerSpotlight:
        return 'player_spotlight';
      case headlineQuote:
        return 'headline_quote';
      case topStats:
        return 'top_stats';
      case transferNews:
        return 'transfer_news';
      case breakingNews:
        return 'breaking_news';
      case matchPreview:
        return 'match_preview';
      case detailedScoreboard:
        return 'detailed_scoreboard';
      case onThisDay:
        return 'on_this_day';
      case startingXI:
        return 'starting_xi';
      case matchStatsComparison:
        return 'match_stats_comparison';
      case tableStandings:
        return 'table_standings';
      case injuryReport:
        return 'injury_report';
      case freeform:
        return 'freeform';
    }
  }

  /// Removed-template intents (pre-minimization inventory) mapped to the
  /// surviving template that absorbed the use case. Keeps old saved drafts,
  /// history snapshots and classifier replies resolving instead of crashing.
  static const Map<String, CardTemplate> _legacyIntentMap = {
    'social_post': CardTemplate.breakingNews,
    'rivalry': CardTemplate.matchStatsComparison,
    'contract_expiry': CardTemplate.transferNews,
    'award_nominee': CardTemplate.topStats,
    'goal': CardTemplate.detailedScoreboard,
    'full_time': CardTemplate.detailedScoreboard,
    'next_up': CardTemplate.matchPreview,
    'substitution': CardTemplate.detailedScoreboard,
    'kit_reveal': CardTemplate.transferNews,
    'signing': CardTemplate.transferNews,
    'birthday': CardTemplate.onThisDay,
    'milestone': CardTemplate.onThisDay,
    'player_of_the_match': CardTemplate.playerSpotlight,
    'profile_qa': CardTemplate.headlineQuote,
    'season_review': CardTemplate.topStats,
    'stats_dashboard': CardTemplate.topStats,
  };

  /// Removed-template enum names (camelCase, as stored in old JSON) mapped to
  /// their survivor. Used by [CardData.fromJson] legacy conversion.
  static const Map<String, CardTemplate> _legacyNameMap = {
    'socialPost': CardTemplate.breakingNews,
    'rivalry': CardTemplate.matchStatsComparison,
    'contractExpiry': CardTemplate.transferNews,
    'awardNominee': CardTemplate.topStats,
    'goal': CardTemplate.detailedScoreboard,
    'fullTime': CardTemplate.detailedScoreboard,
    'nextUp': CardTemplate.matchPreview,
    'substitution': CardTemplate.detailedScoreboard,
    'kitReveal': CardTemplate.transferNews,
    'signing': CardTemplate.transferNews,
    'birthday': CardTemplate.onThisDay,
    'milestone': CardTemplate.onThisDay,
    'playerOfTheMatch': CardTemplate.playerSpotlight,
    'profileQA': CardTemplate.headlineQuote,
    'seasonReview': CardTemplate.topStats,
    'statsDashboard': CardTemplate.topStats,
  };

  /// True when [intent] names a surviving template or a removed legacy one.
  static bool isKnownIntent(String intent) =>
      all.any((t) => t.templateIntent == intent) ||
      _legacyIntentMap.containsKey(intent);

  static CardTemplate fromIntent(String? intent) {
    if (intent == null) return breakingNews;
    final trimmed = intent.trim();
    for (final t in all) {
      if (t.templateIntent == trimmed) return t;
    }
    return _legacyIntentMap[trimmed] ?? breakingNews;
  }

  static CardTemplate fromLegacy(String name) {
    switch (name) {
      case 'playerSpotlight':
        return playerSpotlight;
      case 'headlineQuote':
        return headlineQuote;
      case 'topStats':
        return topStats;
      case 'transferNews':
        return transferNews;
      case 'breakingNews':
        return breakingNews;
      case 'matchPreview':
        return matchPreview;
      case 'detailedScoreboard':
        return detailedScoreboard;
      case 'onThisDay':
        return onThisDay;
      case 'startingXI':
        return startingXI;
      case 'matchStatsComparison':
        return matchStatsComparison;
      case 'tableStandings':
        return tableStandings;
      case 'injuryReport':
        return injuryReport;
      case 'freeform':
        return freeform;
      default:
        return _legacyNameMap[name] ?? breakingNews;
    }
  }
}
