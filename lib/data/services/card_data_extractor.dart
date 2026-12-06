import 'package:injectable/injectable.dart';

import 'dart:convert';

import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/data/services/curator_factory.dart';
import 'package:oreamnos/data/models/ai_provider.dart';

import 'package:oreamnos/domain/services/card_data_normalizer.dart';
import 'package:oreamnos/domain/services/card_template_classifier.dart';
import 'package:oreamnos/domain/services/kickoff_time_normalizer.dart';

@lazySingleton
class CardDataExtractor {
  final Map<String, CardData> _cache = {};
  Set<String> _lastMissingKeys = {};

  /// Missing required keys from the most recent normalization pass.
  Set<String> get lastMissingKeys => Set.unmodifiable(_lastMissingKeys);

  /// Clears the in-memory extraction cache.
  void clearCache() {
    _cache.clear();
    _classifyCache.clear();
  }

  /// Converts UK kick-off times to MYT before the card model sees the brief.
  /// The brief normally comes from an already-normalised generated post, so
  /// this is a no-op there; it matters for direct/OCR-seeded briefs.
  CardBrief _normalizeBriefTimes(CardBrief brief) {
    String normalize(String value) =>
        KickoffTimeNormalizer.normalizeForPrompt(value);
    return brief.copyWith(
      headline: normalize(brief.headline),
      subtext: normalize(brief.subtext),
      microStat: brief.microStat == null ? null : normalize(brief.microStat!),
      fullText: brief.fullText == null ? null : normalize(brief.fullText!),
    );
  }

  Future<CardData> extractCardData({
    required CardBrief brief,
    required AiProvider provider,
    required String modelId,
    required String apiKey,
    CardTemplate? template,
    bool isRefresh = false,
  }) async {
    final effectiveTemplate = template ?? CardTemplate.breakingNews;
    final normalizedBrief = _normalizeBriefTimes(brief);
    final cacheKey =
        '${effectiveTemplate.name}:${normalizedBrief.promptContext.hashCode}';

    if (!isRefresh && _cache.containsKey(cacheKey)) {
      return _cache[cacheKey]!;
    }

    final curator = CuratorFactory.getCurator(provider);
    final res = await curator.extractCardData(
      brief: normalizedBrief,
      modelId: modelId,
      apiKey: apiKey,
      template: effectiveTemplate,
      isRefresh: isRefresh,
    );
    final jsonString = res;

    final cleanedJson = _stripFencesLenient(jsonString);

    try {
      final Map<String, dynamic> jsonMap = _parseLenient(cleanedJson);
      final normalized = CardDataNormalizer.normalize(
        effectiveTemplate,
        jsonMap,
      );
      _lastMissingKeys = normalized.missingKeys;
      final cardData = _mapToCardData(
        normalized.json,
        template,
        normalizedBrief,
      );
      _cache[cacheKey] = cardData;
      return cardData;
    } catch (e) {
      // Fallback 1: Attempt lenient JSON repair on FormatException
      try {
        final repaired = _attemptJsonRepair(cleanedJson);
        final Map<String, dynamic> jsonMap =
            jsonDecode(repaired) as Map<String, dynamic>;
        final normalized = CardDataNormalizer.normalize(
          effectiveTemplate,
          jsonMap,
        );
        _lastMissingKeys = normalized.missingKeys;
        final cardData = _mapToCardData(
          normalized.json,
          template,
          normalizedBrief,
        );
        _cache[cacheKey] = cardData;
        return cardData;
      } catch (_) {}

      // Fallback 2: treat as sparse companion if rich parse fails
      try {
        final fallback = jsonDecode(cleanedJson) as Map<String, dynamic>;
        if (fallback.containsKey('headline') ||
            fallback.containsKey('content') ||
            fallback.containsKey('playerName')) {
          final normalized = CardDataNormalizer.normalize(
            effectiveTemplate,
            fallback,
          );
          _lastMissingKeys = normalized.missingKeys;
          final cardData = _mapToCardData(
            normalized.json,
            template,
            normalizedBrief,
          );
          _cache[cacheKey] = cardData;
          return cardData;
        }
      } catch (_) {}
      throw Exception('Failed to parse CardData JSON: $e\nRaw: $cleanedJson');
    }
  }

  final Map<String, CardTemplateClassification> _classifyCache = {};

  /// Classifies [brief] into a card template with one tiny AI call on the
  /// given provider/model. Results are cached per brief content hash so
  /// re-entering the studio or switching templates never re-pays.
  Future<CardTemplateClassification> classifyCardTemplate({
    required CardBrief brief,
    required AiProvider provider,
    required String modelId,
    required String apiKey,
  }) async {
    final normalizedBrief = _normalizeBriefTimes(brief);
    final cacheKey = normalizedBrief.promptContext.hashCode.toString();
    final cached = _classifyCache[cacheKey];
    if (cached != null) return cached;

    final curator = CuratorFactory.getCurator(provider);
    final raw = await curator.classifyCardTemplate(
      brief: normalizedBrief,
      modelId: modelId,
      apiKey: apiKey,
    );
    final parsed = CardTemplateClassifier.parseAiResponse(raw);
    if (parsed == null) {
      throw FormatException('Unparseable classification response: $raw');
    }
    _classifyCache[cacheKey] = parsed;
    return parsed;
  }

  /// Converts a local-OCR candidate payload into the same typed [CardData]
  /// an AI extraction produces — no API key, no network, no prompt.
  ///
  /// The payload still goes through [CardDataNormalizer] and the shared
  /// `_mapToCardData` factory, so field caps, aliases and missing-field
  /// badges are identical to extracted AI cards.
  CardData extractCardDataFromOcr({
    required Map<String, dynamic> json,
    required CardTemplate template,
    required CardBrief brief,
  }) {
    final normalized = CardDataNormalizer.normalize(template, json);
    _lastMissingKeys = normalized.missingKeys;
    final cardData = _mapToCardData(normalized.json, template, brief);
    _cache['ocr:${template.name}:${json.hashCode}'] = cardData;
    return cardData;
  }

  String _attemptJsonRepair(String raw) {
    var s = raw.trim();
    if (!s.startsWith('{')) {
      final start = s.indexOf('{');
      if (start != -1) s = s.substring(start);
    }
    if (!s.endsWith('}')) {
      final end = s.lastIndexOf('}');
      if (end != -1) s = s.substring(0, end + 1);
    }
    return s
        .replaceAll(RegExp(r',\s*}'), '}')
        .replaceAll(RegExp(r',\s*]'), ']');
  }

  // Lenient fence strip + bracket depth scan (Android parity)
  String _stripFencesLenient(String input) {
    var text = input.trim();
    if (text.startsWith('```json')) {
      text = text.substring(7);
    } else if (text.startsWith('```')) {
      text = text.substring(3);
    }
    if (text.endsWith('```')) {
      text = text.substring(0, text.length - 3);
    }
    text = text.trim();
    // Depth-counting bracket match for first { … }
    final start = text.indexOf('{');
    if (start == -1) return text;
    int depth = 0;
    int end = -1;
    for (int i = start; i < text.length; i++) {
      if (text[i] == '{') depth++;
      if (text[i] == '}') {
        depth--;
        if (depth == 0) {
          end = i;
          break;
        }
      }
    }
    if (end != -1) {
      return text.substring(start, end + 1).trim();
    }
    // Fallback: last }
    final last = text.lastIndexOf('}');
    if (last > start) return text.substring(start, last + 1).trim();
    return text;
  }

  Map<String, dynamic> _parseLenient(String cleaned) {
    try {
      return jsonDecode(cleaned) as Map<String, dynamic>;
    } catch (_) {
      // Try to fix trailing commas (lenient)
      final fixed = cleaned
          .replaceAll(RegExp(r',\s*}'), '}')
          .replaceAll(RegExp(r',\s*]'), ']');
      return jsonDecode(fixed) as Map<String, dynamic>;
    }
  }

  String _s(Map<String, dynamic> m, String key, [String fallback = '']) {
    final v = m[key];
    if (v == null) return fallback;
    final s = CardDataNormalizer.cleanValue(v.toString());
    if (s.isEmpty) return fallback;
    return s;
  }

  int _i(Map<String, dynamic> m, String key, [int fallback = 0]) {
    final v = m[key];
    if (v is int) return v;
    if (v is double) return v.toInt();
    if (v is String) return int.tryParse(v) ?? fallback;
    return fallback;
  }

  double _d(Map<String, dynamic> m, String key, [double fallback = 0.0]) {
    final v = m[key];
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is String) return double.tryParse(v) ?? fallback;
    return fallback;
  }

  List<T> _list<T>(
    Map<String, dynamic> m,
    String key,
    T Function(Map<String, dynamic>) fromJson, {
    int? exact,
  }) {
    final v = m[key];
    if (v is List) {
      final items = v.whereType<Map<String, dynamic>>().map(fromJson).toList();
      if (exact != null) {
        while (items.length < exact) {
          // Pad with N/A placeholder — handled via fallback in factory
          items.add(fromJson({}));
        }
        if (items.length > exact) return items.sublist(0, exact);
      }
      return items;
    }
    return [];
  }

  CardData _mapToCardData(
    Map<String, dynamic> json,
    CardTemplate? requested,
    CardBrief brief,
  ) {
    // If a specific template was requested by the user, honor it.
    // Otherwise fallback to LLM intent classification (removed intents map
    // to their surviving templates via CardTemplate.fromIntent).
    final intent = json['template_intent'] as String?;
    final CardTemplate effective =
        requested ??
        (intent != null
            ? CardTemplate.fromIntent(intent)
            : CardTemplate.breakingNews);

    // Helper to pad stats to exactly 3
    // ignore: no_leading_underscores_for_local_identifiers
    List<StatItem> stats3(Map<String, dynamic> m) {
      final list = _list(
        m,
        'stats',
        (j) => StatItem(
          label: _s(j, 'label', ''),
          value: _s(j, 'value', ''),
          context: _s(j, 'context', ''),
        ),
      );
      while (list.length < 3) {
        list.add(const StatItem(label: '', value: '', context: ''));
      }
      return list.take(3).toList();
    }

    final sparseHeadline = _s(
      json,
      'headline',
      _s(
        json,
        'title',
        _s(json, 'playerName', brief.headline.isEmpty ? '' : brief.headline),
      ),
    );
    final sparseSubtext = _s(
      json,
      'subtext',
      _s(
        json,
        'keyQuote',
        _s(
          json,
          'quote',
          _s(json, 'content', brief.subtext.isEmpty ? '' : brief.subtext),
        ),
      ),
    );
    final sparseMicro =
        json['microStat'] as String? ??
        json['keyAction'] as String? ??
        json['action'] as String? ??
        json['fee'] as String?;

    switch (effective) {
      case CardTemplate.playerSpotlight:
        return CardData.playerSpotlight(
          playerName: _s(
            json,
            'playerName',
            _s(json, 'name', _s(json, 'player', sparseHeadline)),
          ),
          club: _s(json, 'club', _s(json, 'team', _s(json, 'fromTeam', ''))),
          position: _s(json, 'position', _s(json, 'pos', '')),
          rating: _d(json, 'rating'),
          goals: _i(json, 'goals'),
          assists: _i(json, 'assists'),
          minutesPlayed: _i(json, 'minutesPlayed'),
          keyAction: sparseMicro ?? _s(json, 'keyAction'),
          keyQuote: _s(json, 'keyQuote', _s(json, 'quote', sparseSubtext)),
          nationality: _s(json, 'nationality'),
          appearances: _i(json, 'appearances'),
          cleanSheets: _i(json, 'cleanSheets'),
          passes: _i(json, 'passes'),
          tackles: _i(json, 'tackles'),
          suggestedTemplate: effective,
        );
      case CardTemplate.headlineQuote:
        return CardData.headlineQuote(
          headline: _s(json, 'headline', sparseHeadline),
          subtext: _s(json, 'subtext', sparseSubtext),
          quoteAuthor: _s(
            json,
            'quoteAuthor',
            _s(json, 'author', _s(json, 'speaker', _s(json, 'playerName', ''))),
          ),
          authorTitle: _s(
            json,
            'authorTitle',
            _s(json, 'title', _s(json, 'club', '')),
          ),
          category: _s(json, 'category', sparseMicro ?? ''),
          relatedTeams: _s(json, 'relatedTeams', _s(json, 'club', '')),
          suggestedTemplate: effective,
        );
      case CardTemplate.topStats:
        return CardData.topStats(
          matchContext: _s(json, 'matchContext', sparseHeadline),
          stats: stats3(json),
          suggestedTemplate: effective,
        );
      case CardTemplate.transferNews:
        return CardData.transferNews(
          playerName: _s(
            json,
            'playerName',
            _s(json, 'player', _s(json, 'name', sparseHeadline)),
          ),
          action: _s(json, 'action', 'TRANSFER ALERT'),
          fromTeam: _s(
            json,
            'fromTeam',
            _s(json, 'currentClub', _s(json, 'club', '')),
          ),
          toTeam: _s(
            json,
            'toTeam',
            _s(json, 'newClub', _s(json, 'destinationTeam', '')),
          ),
          fee: _s(json, 'fee', sparseMicro ?? ''),
          contractLength: _s(json, 'contractLength'),
          transferType: _s(json, 'transferType', _s(json, 'type', '')),
          quote: _s(json, 'quote', sparseSubtext),
          feeCategory: _s(json, 'feeCategory'),
          medicalCompleted: json['medicalCompleted'] == true,
          workPermit: json['workPermit'] == true,
          agentName: _s(json, 'agentName'),
          suggestedTemplate: effective,
        );
      case CardTemplate.breakingNews:
        return CardData.breakingNews(
          label: _s(json, 'label', '🚨 BREAKING'),
          headline: _s(json, 'headline', sparseHeadline),
          subtext: _s(json, 'subtext', sparseSubtext),
          impactRating: _i(json, 'impactRating', 3),
          relatedTeams: _s(json, 'relatedTeams'),
          name: _s(json, 'name'),
          handle: _s(json, 'handle'),
          metrics: _s(json, 'metrics'),
          suggestedTemplate: effective,
        );
      case CardTemplate.matchPreview:
        return CardData.matchPreview(
          competition: _s(json, 'competition', ''),
          homeTeam: _s(json, 'homeTeam', _s(json, 'team1', '')),
          awayTeam: _s(json, 'awayTeam', _s(json, 'team2', '')),
          homeForm: _s(json, 'homeForm'),
          awayForm: _s(json, 'awayForm'),
          matchTime: _s(json, 'matchTime'),
          stadium: _s(json, 'stadium'),
          referee: _s(json, 'referee'),
          tvChannel: _s(json, 'tvChannel'),
          kickoffTime: _s(json, 'kickoffTime'),
          weather: _s(json, 'weather'),
          capacity: _s(json, 'capacity'),
          suggestedTemplate: effective,
        );
      case CardTemplate.detailedScoreboard:
        return CardData.detailedScoreboard(
          homeTeam: _s(json, 'homeTeam', ''),
          awayTeam: _s(json, 'awayTeam', ''),
          homeScore: _i(json, 'homeScore'),
          awayScore: _i(json, 'awayScore'),
          homeScorers: _s(json, 'homeScorers'),
          awayScorers: _s(json, 'awayScorers'),
          possession: _s(json, 'possession'),
          shotsOnTarget: _s(json, 'shotsOnTarget'),
          competition: _s(json, 'competition'),
          matchStatus: _s(json, 'matchStatus'),
          corners: _s(json, 'corners'),
          fouls: _s(json, 'fouls'),
          yellowCards: _s(json, 'yellowCards'),
          redCards: _s(json, 'redCards'),
          attendance: _s(json, 'attendance'),
          referee: _s(json, 'referee'),
          penaltyShootout: _s(json, 'penaltyShootout'),
          assistProviders: _s(json, 'assistProviders'),
          suggestedTemplate: effective,
        );
      case CardTemplate.onThisDay:
        return CardData.onThisDay(
          dateLabel: _s(json, 'dateLabel'),
          yearsAgo: _i(json, 'yearsAgo'),
          competition: _s(json, 'competition'),
          headline: _s(json, 'headline', sparseHeadline),
          keyStats: _list(
            json,
            'keyStats',
            (j) => StatItem(
              label: _s(j, 'label'),
              value: _s(j, 'value'),
              context: _s(j, 'context'),
            ),
          ),
          venue: _s(json, 'venue'),
          attendance: _s(json, 'attendance'),
          result: _s(json, 'result'),
          significance: _s(json, 'significance', sparseSubtext),
          suggestedTemplate: effective,
        );
      case CardTemplate.startingXI:
        return CardData.startingXI(
          teamName: _s(json, 'teamName'),
          formation: _s(json, 'formation'),
          starters: _list(
            json,
            'starters',
            (j) =>
                LineupPlayer(number: _s(j, 'number'), name: _s(j, 'name', '')),
          ),
          subs: _list(
            json,
            'subs',
            (j) =>
                LineupPlayer(number: _s(j, 'number'), name: _s(j, 'name', '')),
          ),
          manager: _s(json, 'manager'),
          averageAge: _s(json, 'averageAge'),
          keyAbsences: _s(json, 'keyAbsences'),
          captain: _s(json, 'captain'),
          viceCaptain: _s(json, 'viceCaptain'),
          tactics: _s(json, 'tactics'),
          injuredPlayers: _s(json, 'injuredPlayers'),
          suspendedPlayers: _s(json, 'suspendedPlayers'),
          suggestedTemplate: effective,
        );
      case CardTemplate.matchStatsComparison:
        return CardData.matchStatsComparison(
          homeTeam: _s(json, 'homeTeam'),
          awayTeam: _s(json, 'awayTeam'),
          stats: _list(
            json,
            'stats',
            (j) => ComparisonStat(
              label: _s(j, 'label'),
              homeValue: _s(j, 'homeValue'),
              awayValue: _s(j, 'awayValue'),
            ),
          ),
          suggestedTemplate: effective,
        );
      case CardTemplate.tableStandings:
        return CardData.tableStandings(
          leagueName: _s(json, 'leagueName', sparseHeadline),
          matchday: _s(json, 'matchday'),
          standings: _list(
            json,
            'standings',
            (j) => TableRow(
              position: _i(j, 'position'),
              teamName: _s(j, 'teamName'),
              played: _i(j, 'played'),
              won: _i(j, 'won'),
              drawn: _i(j, 'drawn'),
              lost: _i(j, 'lost'),
              points: _i(j, 'points'),
              form: _s(j, 'form'),
            ),
          ).take(5).toList(),
          highlightedTeam: _s(json, 'highlightedTeam'),
          promotionZone: _i(json, 'promotionZone', 4),
          relegationZone: _i(json, 'relegationZone', 18),
          gamesInHand: _s(json, 'gamesInHand'),
          pointsBehindLeader: _s(json, 'pointsBehindLeader'),
          topScorer: _s(json, 'topScorer'),
          topAssists: _s(json, 'topAssists'),
          suggestedTemplate: effective,
        );
      case CardTemplate.injuryReport:
        return CardData.injuryReport(
          teamName: _s(json, 'teamName'),
          reportDate: _s(json, 'reportDate'),
          injuries: _list(
            json,
            'injuries',
            (j) => InjuryItem(
              playerName: _s(j, 'playerName'),
              injury: _s(j, 'injury'),
              status: _s(j, 'status'),
              position: _s(j, 'position'),
              recoveryPercentage: _s(j, 'recoveryPercentage'),
              isLongTerm: j['isLongTerm'] == true,
              surgeryRequired: j['surgeryRequired'] == true,
            ),
          ),
          doubtfits: _list(
            json,
            'doubtfits',
            (j) => InjuryItem(
              playerName: _s(j, 'playerName'),
              injury: _s(j, 'injury'),
              status: _s(j, 'status'),
              position: _s(j, 'position'),
              recoveryPercentage: _s(j, 'recoveryPercentage'),
              isLongTerm: j['isLongTerm'] == true,
              surgeryRequired: j['surgeryRequired'] == true,
            ),
          ),
          returns: _list(
            json,
            'returns',
            (j) => InjuryItem(
              playerName: _s(j, 'playerName'),
              injury: _s(j, 'injury'),
              status: _s(j, 'status'),
              position: _s(j, 'position'),
              recoveryPercentage: _s(j, 'recoveryPercentage'),
              isLongTerm: j['isLongTerm'] == true,
              surgeryRequired: j['surgeryRequired'] == true,
            ),
          ),
          nextMatch: _s(json, 'nextMatch'),
          recoveryPercentage: _s(json, 'recoveryPercentage'),
          suggestedTemplate: effective,
        );
      case CardTemplate.freeform:
        return CardData.sparse(
          headline: _s(json, 'headline'),
          subtext: _s(json, 'subtext'),
          microStat: _s(json, 'microStat'),
          suggestedTemplate: effective,
        );
    }
  }
}
