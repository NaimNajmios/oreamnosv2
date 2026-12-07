import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/facebook_post_record.dart';
import 'package:oreamnos/domain/services/next_post_slot.dart';

FacebookPostRecord _record({
  required String id,
  required DateTime timestamp,
  FacebookPostStatus status = FacebookPostStatus.published,
  DateTime? scheduledAt,
  String pageId = 'page-1',
  bool storyOnly = false,
}) {
  return FacebookPostRecord(
    id: id,
    postId: 'post-$id',
    snippet: 'snippet $id',
    timestamp: timestamp,
    hasImage: false,
    permalink: 'https://facebook.com/post-$id',
    status: status,
    scheduledAt: scheduledAt,
    pageId: pageId,
    isStoryOnly: storyOnly,
  );
}

void main() {
  group('NextPostSlot', () {
    // A Thursday 2:40 PM reference point.
    final now = DateTime(2026, 12, 10, 14, 40);

    test('no records: one gap from now, rounded up to 5 minutes', () {
      final result = NextPostSlot.compute(const [], now: now);
      expect(result.slot, DateTime(2026, 12, 10, 15, 40));
      expect(result.reason, contains('from now'));
    });

    test('after the last published post', () {
      final result = NextPostSlot.compute([
        _record(id: 'a', timestamp: DateTime(2026, 12, 10, 13, 12)),
      ], now: now);
      // 13:12 + 1h = 14:12, but that is before now+10min... anchor is in
      // the past relative to the clamp, so the min lead wins rounded up.
      expect(result.slot, DateTime(2026, 12, 10, 14, 50));
      expect(result.reason, contains('last published post'));
    });

    test('after the last scheduled post when it is later', () {
      final result = NextPostSlot.compute([
        _record(id: 'a', timestamp: DateTime(2026, 12, 10, 10, 0)),
        _record(
          id: 'b',
          timestamp: DateTime(2026, 12, 10, 9, 0),
          status: FacebookPostStatus.scheduled,
          scheduledAt: DateTime(2026, 12, 10, 16, 7),
        ),
      ], now: now);
      // 16:07 + 1h = 17:07 -> ceiled to 17:10.
      expect(result.slot, DateTime(2026, 12, 10, 17, 10));
      expect(result.reason, contains('last scheduled post'));
      expect(result.reason, contains('1 hour'));
    });

    test('published later than scheduled anchors on published', () {
      final result = NextPostSlot.compute([
        _record(
          id: 'b',
          timestamp: DateTime(2026, 12, 10, 9, 0),
          status: FacebookPostStatus.scheduled,
          scheduledAt: DateTime(2026, 12, 10, 15, 0),
        ),
        _record(id: 'a', timestamp: DateTime(2026, 12, 10, 15, 30)),
      ], now: now);
      expect(result.slot, DateTime(2026, 12, 10, 16, 30));
      expect(result.reason, contains('last published post'));
    });

    test('records from other Pages are ignored', () {
      final result = NextPostSlot.compute(
        [
          _record(
            id: 'a',
            timestamp: DateTime(2026, 12, 10, 18, 0),
            pageId: 'other-page',
          ),
        ],
        pageId: 'page-1',
        now: now,
      );
      expect(result.slot, DateTime(2026, 12, 10, 15, 40));
      expect(result.reason, contains('from now'));
    });

    test('failed and story-only records never anchor', () {
      final result = NextPostSlot.compute([
        _record(
          id: 'a',
          timestamp: DateTime(2026, 12, 10, 18, 0),
          status: FacebookPostStatus.failed,
        ),
        _record(
          id: 'b',
          timestamp: DateTime(2026, 12, 10, 18, 0),
          storyOnly: true,
        ),
      ], now: now);
      expect(result.reason, contains('from now'));
    });

    test('clamps at the 30-day maximum', () {
      final result = NextPostSlot.compute([
        _record(
          id: 'a',
          timestamp: DateTime(2026, 12, 10, 10, 0),
          status: FacebookPostStatus.scheduled,
          scheduledAt: now.add(const Duration(days: 40)),
        ),
      ], now: now);
      expect(result.slot, now.add(const Duration(days: 30)));
    });

    test('custom gap is honoured and labelled', () {
      final result = NextPostSlot.compute(
        [_record(id: 'a', timestamp: DateTime(2026, 12, 10, 15, 3))],
        now: now,
        gap: const Duration(minutes: 30),
      );
      // 15:03 + 30m = 15:33 -> ceiled 15:35.
      expect(result.slot, DateTime(2026, 12, 10, 15, 35));
      expect(result.reason, contains('30 minutes'));
    });

    test('result always satisfies the scheduling window', () {
      final cases = <List<FacebookPostRecord>>[
        const [],
        [_record(id: 'a', timestamp: DateTime(2020, 1, 1))],
        [
          _record(
            id: 'a',
            timestamp: DateTime(2027, 6, 1),
            status: FacebookPostStatus.scheduled,
            scheduledAt: DateTime(2027, 6, 1),
          ),
        ],
      ];
      for (final records in cases) {
        final slot = NextPostSlot.compute(records, now: now).slot;
        expect(slot.isBefore(now.add(const Duration(minutes: 10))), isFalse);
        expect(slot.isAfter(now.add(const Duration(days: 30))), isFalse);
      }
    });
  });
}
