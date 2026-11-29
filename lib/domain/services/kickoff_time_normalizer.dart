import 'dart:math' as math;

import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Converts UK wall-clock times in football copy to Malaysia Time (MYT).
///
/// Football articles are overwhelmingly published in UK local time (GMT in
/// winter, BST in summer). The model that translates the copy into Bahasa
/// Malaysia must not be asked to do that arithmetic itself: smaller fallback
/// models get the DST-dependent +7/+8 offset wrong, and `keepStructure`
/// actively tells the model not to change numbers.
///
/// This service rewrites the source text *before* it reaches the model, so
/// the model only has to translate an already-correct
/// `04:00 waktu Malaysia`. The rewrite is deliberately conservative:
///
/// * an explicit `GMT`/`BST`/`UTC`/`UK` zone always converts;
/// * a bare time converts only when the source is a known UK outlet and the
///   sentence carries a kick-off cue;
/// * anything already labelled MYT/Malaysia, or labelled with another zone
///   (CET, ET, PT, ...), is left exactly as written.
///
/// The service is idempotent: text that already carries a `waktu Malaysia`
/// label is returned unchanged, so refine/regenerate cannot double-convert.
class KickoffTimeNormalizer {
  KickoffTimeNormalizer._();

  /// Label appended to every converted time. Kept short enough to still fit
  /// the card `kickoffTime` field (20 chars): `04:00 waktu Malaysia`.
  static const String malaysiaLabel = 'waktu Malaysia';

  /// How far around a time token we look for a zone label / kick-off cue.
  static const int _contextChars = 90;

  static bool _tzReady = false;

  static void _ensureTimeZones() {
    if (_tzReady) return;
    tzdata.initializeTimeZones();
    _tzReady = true;
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Rewrites UK wall-clock times in [text] to Malaysia time.
  ///
  /// [sourceDomain]/[siteName] enable the "known UK outlet" heuristic for
  /// bare times (`kick-off 3pm`) that carry no explicit zone token.
  /// [referenceDate] is used when the text has no nearby date to resolve
  /// British Summer Time; tests pass a fixed date.
  static String normalizeForPrompt(
    String text, {
    DateTime? referenceDate,
    String? sourceDomain,
    String? siteName,
  }) {
    if (text.trim().isEmpty) return text;
    final ref = referenceDate ?? DateTime.now();
    final ukSource = _isUkSource(sourceDomain, siteName);
    final edits = <_Edit>[];

    for (final match in _findTimes(text)) {
      final conversion = _decide(text, match, ukSource, ref);
      if (conversion == null) continue;
      edits.add(_Edit(match.start, match.end, conversion.replacement));
      if (conversion.crossesMidnight) {
        _addDateShiftEdits(text, match, conversion.date, edits);
      }
    }

    return _applyEdits(text, edits);
  }

  /// Safety net for model output: only fixes tokens that still carry an
  /// explicit UK zone marker (`GMT`, `BST`, `UTC`, `UK time`, `waktu UK`).
  ///
  /// Bare times are intentionally ignored here — by the time the model has
  /// rendered them as BM prose there is no reliable way to know whether the
  /// original was UK time. Pre-normalisation is the primary mechanism.
  static String normalizeGeneratedText(String text) {
    if (text.trim().isEmpty) return text;
    final ref = DateTime.now();
    final edits = <_Edit>[];

    for (final match in _findTimes(text)) {
      if (!_isUkZone(match.zone)) continue;
      final before = text
          .substring(math.max(0, match.start - _contextChars), match.start)
          .toLowerCase();
      final after = text
          .substring(
            match.end,
            math.min(text.length, match.end + _contextChars),
          )
          .toLowerCase();
      if (_hasMalaysiaLabel(before) || _hasMalaysiaLabel(after)) continue;

      final date = _findDateNear(text, match.start, ref);
      final myt = _toMalaysia(date.date, match.hour, match.minute, match.zone);
      final crosses = !_sameDay(myt, date.date);
      edits.add(
        _Edit(
          match.start,
          match.end,
          '${_two(myt.hour)}:${_two(myt.minute)} $malaysiaLabel',
        ),
      );
      if (crosses) {
        _addDateShiftEdits(text, match, date, edits);
      }
    }

    return _applyEdits(text, edits);
  }

  /// Applies [normalizeGeneratedText] to a post's title and body.
  static CuratedPost normalizeCuratedPost(CuratedPost post) {
    final title = normalizeGeneratedText(post.title);
    final body = normalizeGeneratedText(post.bodyMarkdown);
    if (title == post.title && body == post.bodyMarkdown) return post;
    return post.copyWith(title: title, bodyMarkdown: body);
  }

  /// True when [text] contains a clock time carrying an explicit UK zone.
  static bool containsUkTime(String text) =>
      _findTimes(text).any((m) => _isUkZone(m.zone));

  // ---------------------------------------------------------------------------
  // Detection
  // ---------------------------------------------------------------------------

  static final RegExp _colonTime = RegExp(r'(\d{1,2}):(\d{2})');
  static final RegExp _dotTime = RegExp(r'(\d{1,2})\.(\d{2})');
  static final RegExp _ampmTime = RegExp(
    r'(\d{1,2})(?:[:.](\d{2}))?\s*(a\.m\.|p\.m\.|am|pm|a\.m|p\.m)(?![a-z])',
    caseSensitive: false,
  );

  static final RegExp _zoneSuffix = RegExp(
    r'\s*(GMT|BST|UTC|UK\s*TIME|WAKTU\s*UK|UK|MYT|MALAYSIA\s*TIME|'
    r'WAKTU\s*MALAYSIA|CET|CEST|ET|EST|EDT|PT|PST|PDT|AEST|AEDT|SGT|HKT|'
    r'JST|IST)\b',
    caseSensitive: false,
  );

  static final RegExp _malaysiaLabelRe = RegExp(
    r'\b(myt|waktu\s+malaysia|malaysia\s+time)\b',
    caseSensitive: false,
  );

  static final RegExp _kickoffCue = RegExp(
    r'\b(kick[\s-]?off|kickoff|ko|starts?|starting|live|coverage|tune\s+in|'
    r'watch|bermula|mula|dijadualkan|perlawanan|fixture|match|game|jam)\b',
    caseSensitive: false,
  );

  static final RegExp _weekdayRe = RegExp(
    r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday|'
    r'mon|tue|tues|wed|thu|thur|thurs|fri|sat|sun|'
    r'isnin|selasa|rabu|khamis|jumaat|sabtu|ahad|'
    r'isn|sel|rab|kha|jum|sab|ahd)\b',
    caseSensitive: false,
  );

  static List<_TimeMatch> _findTimes(String text) {
    final found = <_TimeMatch>[];

    void addMatches(
      RegExp pattern, {
      required bool isAmPm,
      bool isDot = false,
    }) {
      for (final m in pattern.allMatches(text)) {
        final start = m.start;
        final end = m.end;
        if (start > 0) {
          final prev = text.codeUnitAt(start - 1);
          if (_isDigit(prev)) continue;
          if (!isDot && prev == 0x3A) continue; // ':'
          if (isDot && prev == 0x2E) continue; // '.'
        }
        if (end < text.length && _isDigit(text.codeUnitAt(end))) continue;

        final hourRaw = int.parse(m.group(1)!);
        final minuteRaw = m.group(2);
        final minute = minuteRaw == null ? 0 : int.parse(minuteRaw);
        if (hourRaw > 23 || minute > 59) continue;

        var hour = hourRaw;
        if (isAmPm) {
          if (hourRaw < 1 || hourRaw > 12) continue;
          final suffix = m.group(3)!.toLowerCase().replaceAll('.', '');
          if (suffix == 'pm' && hour < 12) hour += 12;
          if (suffix == 'am' && hour == 12) hour = 0;
        }

        final zoneMatch = _zoneSuffix.matchAsPrefix(text, end);
        final zone = _zoneKind(zoneMatch?.group(1));
        final zoneEnd = zoneMatch?.end ?? end;

        found.add(
          _TimeMatch(
            start: start,
            end: zoneEnd,
            hour: hour,
            minute: minute,
            zone: zone,
            isDot: isDot,
          ),
        );
      }
    }

    addMatches(_colonTime, isAmPm: false);
    addMatches(_dotTime, isAmPm: false, isDot: true);
    addMatches(_ampmTime, isAmPm: true);

    // Prefer the longest match when patterns overlap (e.g. "8:00 pm" wins
    // over "8:00"), then drop any remaining overlap.
    found.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) return byStart;
      return b.end.compareTo(a.end);
    });
    final out = <_TimeMatch>[];
    var lastEnd = -1;
    for (final match in found) {
      if (match.start < lastEnd) continue;
      out.add(match);
      lastEnd = match.end;
    }
    return out;
  }

  static _Conversion? _decide(
    String text,
    _TimeMatch match,
    bool ukSource,
    DateTime ref,
  ) {
    if (match.zone == _Zone.myt || match.zone == _Zone.other) return null;

    final before = text
        .substring(math.max(0, match.start - _contextChars), match.start)
        .toLowerCase();
    final after = text
        .substring(match.end, math.min(text.length, match.end + _contextChars))
        .toLowerCase();
    if (_hasMalaysiaLabel(before) || _hasMalaysiaLabel(after)) return null;

    final hasUkZone = _isUkZone(match.zone);
    if (!hasUkZone && !(ukSource && _kickoffCue.hasMatch('$before $after'))) {
      return null;
    }
    // Dot-separated times are ambiguous with decimals ("1.50 goals"): only
    // convert them when the zone is explicit. Bare dot times with am/pm are
    // already matched by `_ampmTime`.
    if (match.isDot && !hasUkZone) return null;

    final date = _findDateNear(text, match.start, ref);
    final myt = _toMalaysia(date.date, match.hour, match.minute, match.zone);
    return _Conversion(
      '${_two(myt.hour)}:${_two(myt.minute)} $malaysiaLabel',
      !_sameDay(myt, date.date),
      date,
    );
  }

  static bool _isUkZone(_Zone zone) =>
      zone == _Zone.gmt || zone == _Zone.bst || zone == _Zone.uk;

  static bool _hasMalaysiaLabel(String text) => _malaysiaLabelRe.hasMatch(text);

  static bool _isDigit(int codeUnit) => codeUnit >= 0x30 && codeUnit <= 0x39;

  // ---------------------------------------------------------------------------
  // Conversion
  // ---------------------------------------------------------------------------

  /// [date] carries the source calendar day; [hour]/[minute] are the source
  /// wall-clock time. Returns the MYT wall-clock as a UTC [DateTime].
  static DateTime _toMalaysia(DateTime date, int hour, int minute, _Zone zone) {
    // GMT/UTC are absolute, so the wall clock is already UTC.
    if (zone == _Zone.gmt) {
      return DateTime.utc(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      ).add(const Duration(hours: 8));
    }
    // BST is fixed at UTC+1; MYT is UTC+8, so the wall clock moves +7h.
    if (zone == _Zone.bst) {
      return DateTime.utc(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
      ).add(const Duration(hours: 7));
    }
    // Unknown UK zone: let the timezone database resolve GMT vs BST for the
    // source date (handles historical rules and future years correctly).
    _ensureTimeZones();
    final london = tz.getLocation('Europe/London');
    final wall = tz.TZDateTime(
      london,
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
    return wall.toUtc().add(const Duration(hours: 8));
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _two(int value) => value.toString().padLeft(2, '0');

  // ---------------------------------------------------------------------------
  // Source heuristics
  // ---------------------------------------------------------------------------

  static const List<String> _ukHosts = [
    'bbc.co.uk',
    'bbc.com',
    'skysports.com',
    'theguardian.com',
    'telegraph.co.uk',
    'dailymail.co.uk',
    'mirror.co.uk',
    'independent.co.uk',
    'standard.co.uk',
    'thetimes.co.uk',
    'express.co.uk',
    'thesun.co.uk',
    'talksport.com',
    'premierleague.com',
    'efl.com',
    'thefa.com',
    'manutd.com',
    'liverpoolfc.com',
    'arsenal.com',
    'chelseafc.com',
    'mancity.com',
    'tottenhamhotspur.com',
  ];

  static const List<String> _ukSiteNames = [
    'bbc',
    'sky sports',
    'the guardian',
    'guardian',
    'telegraph',
    'daily mail',
    'mirror',
    'independent',
    'premier league',
    'efl',
  ];

  static bool _isUkSource(String? domain, String? siteName) {
    final d = (domain ?? '').trim().toLowerCase();
    if (d.isNotEmpty) {
      for (final host in _ukHosts) {
        if (d == host || d.endsWith('.$host')) return true;
      }
    }
    final s = (siteName ?? '').trim().toLowerCase();
    if (s.isNotEmpty) {
      for (final name in _ukSiteNames) {
        if (s.contains(name)) return true;
      }
    }
    return false;
  }

  // ---------------------------------------------------------------------------
  // Date + weekday context
  // ---------------------------------------------------------------------------

  static const Map<String, int> _months = {
    'january': 1,
    'jan': 1,
    'february': 2,
    'feb': 2,
    'march': 3,
    'mar': 3,
    'april': 4,
    'apr': 4,
    'may': 5,
    'june': 6,
    'jun': 6,
    'july': 7,
    'jul': 7,
    'august': 8,
    'aug': 8,
    'september': 9,
    'sep': 9,
    'sept': 9,
    'october': 10,
    'oct': 10,
    'november': 11,
    'nov': 11,
    'december': 12,
    'dec': 12,
  };

  static const String _monthPattern =
      r'(january|february|march|april|may|june|july|august|september|october|'
      r'november|december|jan|feb|mar|apr|jun|jul|aug|sep|sept|oct|nov|dec)';

  static final RegExp _dateDmy = RegExp(
    r'\b(\d{1,2})(?:st|nd|rd|th)?\s+' + _monthPattern + r'(?:\s+(\d{4}))?\b',
    caseSensitive: false,
  );

  static final RegExp _dateMdy = RegExp(
    r'\b' + _monthPattern + r'\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b',
    caseSensitive: false,
  );

  static final RegExp _dateIso = RegExp(r'\b(\d{4})-(\d{2})-(\d{2})\b');

  static final RegExp _dateNumericSlash = RegExp(
    r'\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b',
  );

  static final RegExp _dateNumericDot = RegExp(
    r'\b(\d{1,2})\.(\d{1,2})\.(\d{2,4})\b',
  );

  static _DateInfo _findDateNear(String text, int index, DateTime ref) {
    final lineStart = text.lastIndexOf('\n', index);
    final lineEnd = text.indexOf('\n', index);
    final from = lineStart == -1 ? 0 : lineStart;
    final to = lineEnd == -1 ? text.length : lineEnd;
    final line = text.substring(from, to);

    final lineDate = _closestDate(line, index - from, ref, offset: from);
    if (lineDate != null) {
      return _DateInfo(lineDate.date, lineDate, sameLine: true);
    }
    final global = _closestDate(text, index, ref);
    if (global != null) {
      return _DateInfo(global.date, global, sameLine: false);
    }
    return _DateInfo(_dateOnly(ref), null, sameLine: false);
  }

  static _DateCandidate? _closestDate(
    String text,
    int index,
    DateTime ref, {
    int offset = 0,
  }) {
    final candidates = <_DateCandidate>[];

    void collect(
      RegExp pattern,
      _DateKind kind,
      DateTime? Function(Match m) build,
    ) {
      for (final m in pattern.allMatches(text)) {
        final date = build(m);
        if (date == null) continue;
        candidates.add(
          _DateCandidate(date, (m.start - index).abs(), m, kind, offset),
        );
      }
    }

    collect(_dateDmy, _DateKind.dmy, (m) {
      final month = _months[m.group(2)!.toLowerCase()];
      if (month == null) return null;
      return _buildDate(int.parse(m.group(1)!), month, m.group(3), ref);
    });
    collect(_dateMdy, _DateKind.mdy, (m) {
      final month = _months[m.group(1)!.toLowerCase()];
      if (month == null) return null;
      return _buildDate(int.parse(m.group(2)!), month, m.group(3), ref);
    });
    collect(_dateIso, _DateKind.iso, (m) {
      return _buildDate(
        int.parse(m.group(3)!),
        int.parse(m.group(2)!),
        m.group(1),
        ref,
      );
    });
    collect(_dateNumericSlash, _DateKind.slash, (m) {
      // UK copy uses day/month order.
      return _buildDate(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        m.group(3),
        ref,
      );
    });
    collect(_dateNumericDot, _DateKind.dot, (m) {
      return _buildDate(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        m.group(3),
        ref,
      );
    });

    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.distance.compareTo(b.distance));
    return candidates.first;
  }

  static DateTime? _buildDate(
    int day,
    int month,
    String? yearRaw,
    DateTime ref,
  ) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final int year;
    if (yearRaw != null) {
      var parsed = int.parse(yearRaw);
      if (parsed < 100) parsed += 2000;
      year = parsed;
    } else {
      year = _resolveYear(month, day, ref);
    }
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null; // e.g. 31 February
    }
    return date;
  }

  static int _resolveYear(int month, int day, DateTime ref) {
    var best = ref.year;
    var bestDiff = 1 << 30;
    for (final year in [ref.year - 1, ref.year, ref.year + 1]) {
      final date = DateTime(year, month, day);
      if (date.month != month || date.day != day) continue;
      final diff = date
          .difference(DateTime(ref.year, ref.month, ref.day))
          .inDays
          .abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = year;
      }
    }
    return best;
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime _nextDay(DateTime value) =>
      _dateOnly(value).add(const Duration(days: 1));

  /// Adds edits that keep an explicit date and/or weekday consistent when the
  /// MYT conversion rolls into the next calendar day.
  static void _addDateShiftEdits(
    String text,
    _TimeMatch match,
    _DateInfo date,
    List<_Edit> edits,
  ) {
    final candidate = date.candidate;
    if (date.sameLine && candidate != null) {
      edits.add(
        _Edit(
          candidate.start,
          candidate.end,
          _shiftDateText(candidate, _nextDay(candidate.date)),
        ),
      );
    }
    // With an explicit date, look for the weekday next to that date; without
    // one, look next to the time itself.
    final weekday = date.sameLine && candidate != null
        ? _findWeekday(text, candidate.start, candidate.end)
        : _findWeekday(text, match.start, match.end);
    if (weekday != null) {
      edits.add(
        _Edit(weekday.start, weekday.end, _nextWeekdayToken(weekday.token)),
      );
    }
  }

  static String _shiftDateText(_DateCandidate candidate, DateTime shifted) {
    final m = candidate.match;
    final raw = m.group(0)!;
    switch (candidate.kind) {
      case _DateKind.dmy:
        final dayRaw = m.group(1)!;
        final monthRaw = m.group(2)!;
        final yearRaw = m.group(3);
        final month = _monthFor(monthRaw, shifted.month);
        final suffix = _hasOrdinal(raw, dayRaw) ? _ordinal(shifted.day) : '';
        final yearPart = yearRaw == null ? '' : ' ${shifted.year}';
        return '${_dayText(dayRaw, shifted.day)}$suffix $month$yearPart';
      case _DateKind.mdy:
        final monthRaw = m.group(1)!;
        final dayRaw = m.group(2)!;
        final yearRaw = m.group(3);
        final month = _monthFor(monthRaw, shifted.month);
        final suffix = _hasOrdinal(raw, dayRaw) ? _ordinal(shifted.day) : '';
        final comma = raw.contains(',') ? ',' : '';
        final yearPart = yearRaw == null ? '' : '$comma ${shifted.year}';
        return '$month ${_dayText(dayRaw, shifted.day)}$suffix$yearPart';
      case _DateKind.iso:
        return '${shifted.year}-${_two(shifted.month)}-${_two(shifted.day)}';
      case _DateKind.slash:
      case _DateKind.dot:
        final separator = candidate.kind == _DateKind.dot ? '.' : '/';
        final dayRaw = m.group(1)!;
        final monthRaw = m.group(2)!;
        final yearRaw = m.group(3);
        final monthText = monthRaw.length == 2 && monthRaw.startsWith('0')
            ? _two(shifted.month)
            : shifted.month.toString();
        final yearPart = yearRaw == null
            ? ''
            : '$separator${_yearText(yearRaw, shifted.year)}';
        return '${_dayText(dayRaw, shifted.day)}$separator$monthText$yearPart';
    }
  }

  static String _dayText(String original, int day) =>
      original.length == 2 && original.startsWith('0')
      ? _two(day)
      : day.toString();

  static bool _hasOrdinal(String raw, String dayRaw) => RegExp(
    '${RegExp.escape(dayRaw)}(st|nd|rd|th)\\b',
    caseSensitive: false,
  ).hasMatch(raw);

  static String _yearText(String original, int year) => original.length <= 2
      ? (year % 100).toString().padLeft(2, '0')
      : year.toString();

  static String _ordinal(int day) {
    if (day >= 11 && day <= 13) return 'th';
    switch (day % 10) {
      case 1:
        return 'st';
      case 2:
        return 'nd';
      case 3:
        return 'rd';
      default:
        return 'th';
    }
  }

  static const Map<int, String> _monthFull = {
    1: 'January',
    2: 'February',
    3: 'March',
    4: 'April',
    5: 'May',
    6: 'June',
    7: 'July',
    8: 'August',
    9: 'September',
    10: 'October',
    11: 'November',
    12: 'December',
  };

  static const Map<int, String> _monthShort = {
    1: 'Jan',
    2: 'Feb',
    3: 'Mar',
    4: 'Apr',
    5: 'May',
    6: 'Jun',
    7: 'Jul',
    8: 'Aug',
    9: 'Sep',
    10: 'Oct',
    11: 'Nov',
    12: 'Dec',
  };

  static const Set<String> _monthAbbrev = {
    'jan',
    'feb',
    'mar',
    'apr',
    'jun',
    'jul',
    'aug',
    'sep',
    'sept',
    'oct',
    'nov',
    'dec',
  };

  static String _monthFor(String original, int month) {
    final lower = original.toLowerCase();
    final name = _monthAbbrev.contains(lower)
        ? _monthShort[month]!
        : _monthFull[month]!;
    if (original == original.toUpperCase()) return name.toUpperCase();
    if (original.isNotEmpty && original[0] == original[0].toUpperCase()) {
      return name;
    }
    return name.toLowerCase();
  }

  static final RegExp _weekdayConnector = RegExp(
    r'^[\s,;:•\-–—]*'
    r'(?:(?:at|on|jam|pukul|waktu|time|kick[\s-]?off|ko|fixture|match)'
    r'[\s,;:•\-–—]*)*$',
    caseSensitive: false,
  );

  static _WeekdayMatch? _findWeekday(String text, int start, int end) {
    final from = math.max(0, start - 70);
    final to = math.min(text.length, end + 50);
    final window = text.substring(from, to);
    _WeekdayMatch? best;
    var bestDistance = 1 << 30;
    for (final m in _weekdayRe.allMatches(window)) {
      final absoluteStart = from + m.start;
      final absoluteEnd = from + m.end;
      // Only shift a weekday that is glued to the time (optionally through a
      // small connector). This keeps "Saturday's 3-0 win ... 20:00 GMT" from
      // rewriting the weekday of the match that already happened.
      final gap = absoluteEnd <= start
          ? text.substring(absoluteEnd, start)
          : (end <= absoluteStart ? text.substring(end, absoluteStart) : '');
      if (!_weekdayConnector.hasMatch(gap)) continue;
      final distance = (absoluteStart - start).abs();
      if (distance >= bestDistance) continue;
      bestDistance = distance;
      best = _WeekdayMatch(absoluteStart, absoluteEnd, m.group(1)!);
    }
    return best;
  }

  static const List<String> _enFull = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const List<String> _enShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const List<String> _msFull = [
    'Isnin',
    'Selasa',
    'Rabu',
    'Khamis',
    'Jumaat',
    'Sabtu',
    'Ahad',
  ];
  static const List<String> _msShort = [
    'Isn',
    'Sel',
    'Rab',
    'Kha',
    'Jum',
    'Sab',
    'Ahd',
  ];

  static String _nextWeekdayToken(String token) {
    final lower = token.toLowerCase();
    var index = _indexOfIgnoreCase(_enFull, lower);
    if (index >= 0) return _enFull[(index + 1) % 7];
    index = _indexOfIgnoreCase(_enShort, lower);
    if (index >= 0) return _enShort[(index + 1) % 7];
    index = _indexOfIgnoreCase(_msFull, lower);
    if (index >= 0) return _msFull[(index + 1) % 7];
    index = _indexOfIgnoreCase(_msShort, lower);
    if (index >= 0) return _msShort[(index + 1) % 7];
    // Common abbreviation variants.
    if (lower == 'tues') return 'Wed';
    if (lower == 'thur' || lower == 'thurs') return 'Fri';
    return token;
  }

  static int _indexOfIgnoreCase(List<String> values, String lower) {
    for (var i = 0; i < values.length; i++) {
      if (values[i].toLowerCase() == lower) return i;
    }
    return -1;
  }

  // ---------------------------------------------------------------------------
  // Edit application
  // ---------------------------------------------------------------------------

  static String _applyEdits(String text, List<_Edit> edits) {
    if (edits.isEmpty) return text;
    edits.sort((a, b) => b.start.compareTo(a.start));
    var out = text;
    var lastStart = text.length + 1;
    for (final edit in edits) {
      if (edit.end > lastStart) continue; // overlapping edit, skip
      out = out.replaceRange(edit.start, edit.end, edit.replacement);
      lastStart = edit.start;
    }
    return out;
  }
}

enum _Zone { none, gmt, bst, uk, myt, other }

_Zone _zoneKind(String? raw) {
  if (raw == null) return _Zone.none;
  final zone = raw.toUpperCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  switch (zone) {
    case 'GMT':
    case 'UTC':
      return _Zone.gmt;
    case 'BST':
      return _Zone.bst;
    case 'UK':
    case 'UK TIME':
    case 'WAKTU UK':
      return _Zone.uk;
    case 'MYT':
    case 'MALAYSIA TIME':
    case 'WAKTU MALAYSIA':
      return _Zone.myt;
    default:
      return _Zone.other;
  }
}

class _TimeMatch {
  const _TimeMatch({
    required this.start,
    required this.end,
    required this.hour,
    required this.minute,
    required this.zone,
    required this.isDot,
  });

  final int start;
  final int end;
  final int hour;
  final int minute;
  final _Zone zone;
  final bool isDot;
}

class _Conversion {
  const _Conversion(this.replacement, this.crossesMidnight, this.date);

  final String replacement;
  final bool crossesMidnight;
  final _DateInfo date;
}

enum _DateKind { dmy, mdy, iso, slash, dot }

class _DateInfo {
  const _DateInfo(this.date, this.candidate, {required this.sameLine});

  final DateTime date;
  final _DateCandidate? candidate;
  final bool sameLine;
}

class _DateCandidate {
  const _DateCandidate(
    this.date,
    this.distance,
    this.match,
    this.kind,
    this.offset,
  );

  final DateTime date;
  final int distance;
  final Match match;
  final _DateKind kind;
  final int offset;

  int get start => offset + match.start;
  int get end => offset + match.end;
}

class _WeekdayMatch {
  const _WeekdayMatch(this.start, this.end, this.token);

  final int start;
  final int end;
  final String token;
}

class _Edit {
  const _Edit(this.start, this.end, this.replacement);

  final int start;
  final int end;
  final String replacement;
}
