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

  /// Removed-template names (pre-minimization inventory) mapped to the
  /// surviving template that absorbed the use case — the single absorption
  /// boundary for every template name entering from outside (classifier
  /// replies, LLM intents, saved drafts, history snapshots). Both spellings
  /// are keyed: snake_case intents (`player_of_the_match`) and camelCase enum
  /// names (`playerOfTheMatch`), since drafts carry either. Mappings match
  /// docs/card-minimization-decisions.md exactly (e.g. milestone/birthday →
  /// onThisDay, profileQA → headlineQuote, kitReveal → transferNews);
  /// injuryReport is a survivor, not a legacy name. Unknown names fall back
  /// to [breakingNews] (never throw). `sparse` is a CardData variant, not a
  /// template, so it cannot be the fallback.
  static const Map<String, CardTemplate> _legacyAbsorption = {
    'social_post': CardTemplate.breakingNews,
    'socialPost': CardTemplate.breakingNews,
    'rivalry': CardTemplate.matchStatsComparison,
    'contract_expiry': CardTemplate.transferNews,
    'contractExpiry': CardTemplate.transferNews,
    'award_nominee': CardTemplate.topStats,
    'awardNominee': CardTemplate.topStats,
    'goal': CardTemplate.detailedScoreboard,
    'full_time': CardTemplate.detailedScoreboard,
    'fullTime': CardTemplate.detailedScoreboard,
    'next_up': CardTemplate.matchPreview,
    'nextUp': CardTemplate.matchPreview,
    'substitution': CardTemplate.detailedScoreboard,
    'kit_reveal': CardTemplate.transferNews,
    'kitReveal': CardTemplate.transferNews,
    'signing': CardTemplate.transferNews,
    'birthday': CardTemplate.onThisDay,
    'milestone': CardTemplate.onThisDay,
    'player_of_the_match': CardTemplate.playerSpotlight,
    'playerOfTheMatch': CardTemplate.playerSpotlight,
    'profile_qa': CardTemplate.headlineQuote,
    'profileQA': CardTemplate.headlineQuote,
    'season_review': CardTemplate.topStats,
    'seasonReview': CardTemplate.topStats,
    'stats_dashboard': CardTemplate.topStats,
    'statsDashboard': CardTemplate.topStats,
  };

  /// True when [intent] names a surviving template (by intent or enum name)
  /// or a removed legacy one (either spelling).
  static bool isKnownIntent(String intent) {
    final trimmed = intent.trim();
    return all.any((t) => t.templateIntent == trimmed || t.name == trimmed) ||
        _legacyAbsorption.containsKey(trimmed);
  }

  /// Resolves any external template name — surviving intent, surviving enum
  /// name, or removed legacy name in either spelling — to its template.
  /// Null/blank/unknown resolve to [breakingNews]; never throws.
  static CardTemplate absorb(String? raw) {
    if (raw == null) return breakingNews;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return breakingNews;
    for (final t in all) {
      if (t.templateIntent == trimmed || t.name == trimmed) return t;
    }
    return _legacyAbsorption[trimmed] ?? breakingNews;
  }

  /// Back-compat wrapper over [absorb] for intent-shaped inputs.
  static CardTemplate fromIntent(String? intent) => absorb(intent);

  /// Back-compat wrapper over [absorb] for stored enum-name inputs.
  static CardTemplate fromLegacy(String name) => absorb(name);
}
