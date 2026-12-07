import 'package:oreamnos/domain/models/facebook_post_record.dart';

/// The suggested next posting time and why it was chosen, for the
/// schedule sheet's one-tap button.
class NextPostSlotResult {
  const NextPostSlotResult({required this.slot, required this.reason});

  final DateTime slot;
  final String reason;
}

/// Pure "when should the next post go out" calculation.
///
/// Anchor = the later of the Page's last published post and its last
/// scheduled post; the slot is the anchor plus the configured gap,
/// rounded **up** to the next 5 minutes and clamped into Facebook's
/// scheduling window (10 minutes to 30 days — the same constants
/// `FacebookDraftNotifier.scheduleValidationError` validates against,
/// passed in by the caller so they stay defined in exactly one place).
///
/// No Flutter, no providers, no I/O: deterministic and unit-testable.
class NextPostSlot {
  static const Duration defaultMinLead = Duration(minutes: 10);
  static const Duration defaultMaxLead = Duration(days: 30);

  static NextPostSlotResult compute(
    List<FacebookPostRecord> records, {
    String pageId = '',
    DateTime? now,
    Duration gap = const Duration(hours: 1),
    Duration minLead = defaultMinLead,
    Duration maxLead = defaultMaxLead,
  }) {
    final reference = now ?? DateTime.now();
    final effectiveGap = gap <= Duration.zero ? const Duration(hours: 1) : gap;

    DateTime? lastPublished;
    DateTime? lastScheduled;
    for (final record in records) {
      if (pageId.isNotEmpty && record.pageId != pageId) continue;
      if (record.isFailed || record.isStoryOnly) continue;
      if (record.isPublished) {
        if (lastPublished == null || record.timestamp.isAfter(lastPublished)) {
          lastPublished = record.timestamp;
        }
      } else if (record.isScheduled && record.scheduledAt != null) {
        if (lastScheduled == null ||
            record.scheduledAt!.isAfter(lastScheduled)) {
          lastScheduled = record.scheduledAt;
        }
      }
    }

    final DateTime? anchor;
    final String anchorLabel;
    if (lastScheduled != null &&
        (lastPublished == null || !lastPublished.isAfter(lastScheduled))) {
      anchor = lastScheduled;
      anchorLabel = 'your last scheduled post';
    } else if (lastPublished != null) {
      anchor = lastPublished;
      anchorLabel = 'your last published post';
    } else {
      anchor = null;
      anchorLabel = '';
    }

    final gapLabel = _gapLabel(effectiveGap);
    var candidate = anchor == null
        ? reference.add(effectiveGap)
        : anchor.add(effectiveGap);
    candidate = _ceilToFiveMinutes(candidate);

    final minAllowed = reference.add(minLead);
    if (candidate.isBefore(minAllowed)) {
      candidate = _ceilToFiveMinutes(minAllowed);
    }
    final maxAllowed = reference.add(maxLead);
    if (candidate.isAfter(maxAllowed)) {
      candidate = maxAllowed;
    }

    final reason = anchor == null
        ? 'No recent posts for this Page — $gapLabel from now'
        : '$gapLabel after $anchorLabel';
    return NextPostSlotResult(slot: candidate, reason: reason);
  }

  /// Rounds [value] up to the next 5-minute boundary (local device time).
  /// A time already exactly on a boundary (zero seconds) stays put.
  static DateTime _ceilToFiveMinutes(DateTime value) {
    final hasSeconds =
        value.second > 0 || value.millisecond > 0 || value.microsecond > 0;
    final minutes = value.hour * 60 + value.minute;
    final remainder = minutes % 5;
    var add = (5 - remainder) % 5;
    if (add == 0 && hasSeconds) add = 5;
    return DateTime(
      value.year,
      value.month,
      value.day,
    ).add(Duration(minutes: minutes + add));
  }

  static String _gapLabel(Duration gap) {
    final minutes = gap.inMinutes;
    if (minutes < 60) return '$minutes minute${minutes == 1 ? '' : 's'}';
    final hours = minutes / 60;
    final whole = hours == hours.truncateToDouble();
    final text = whole
        ? hours.toInt().toString()
        : hours.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return '$text hour${whole && hours == 1 ? '' : 's'}';
  }
}
