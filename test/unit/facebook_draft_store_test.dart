import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/data/services/facebook_draft_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docs;
  const channel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    docs = await Directory.systemTemp.createTemp('oreamnos_docs');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getApplicationDocumentsDirectory') {
            return docs.path;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (docs.existsSync()) await docs.delete(recursive: true);
  });

  Future<FacebookDraftStore> makeStore() async {
    final prefs = await SharedPreferences.getInstance();
    return FacebookDraftStore(prefs);
  }

  FacebookDraftRecord record(
    String id, {
    String text = 'Draft',
    List<Map<String, dynamic>> media = const [],
    DateTime? at,
  }) {
    return FacebookDraftRecord(
      id: id,
      text: text,
      media: media,
      pageId: '123',
      pageName: 'Trace',
      mode: 'now',
      updatedAt: at ?? DateTime.now(),
    );
  }

  test(
    'save, newest-first ordering and soft cap at 20 (no deletion)',
    () async {
      final store = await makeStore();
      final base = DateTime(2026, 1, 1);
      DraftSaveResult? lastResult;
      for (var i = 0; i < 21; i++) {
        lastResult = await store.save(
          record(
            'd$i',
            text: 'Draft $i',
            at: base.add(Duration(minutes: i)),
          ),
        );
      }
      final all = store.loadAll();
      // Advisory limit exceeded: the 21st draft is kept, nothing is deleted,
      // and the caller is told via DraftSavedOverLimit.
      expect(all, hasLength(FacebookDraftStore.maxDrafts + 1));
      expect(all.first.id, 'd20');
      expect(all.last.id, 'd0');
      expect(lastResult, isA<DraftSavedOverLimit>());
      final overLimit = lastResult as DraftSavedOverLimit;
      expect(overLimit.count, FacebookDraftStore.maxDrafts + 1);
      expect(overLimit.oldest.id, 'd0');
    },
  );

  test('save within the limit reports DraftSaved', () async {
    final store = await makeStore();
    final result = await store.save(record('only'));
    expect(result, isA<DraftSaved>());
  });

  test('save past the hard backstop evicts oldest and reports them', () async {
    final store = await makeStore();
    final base = DateTime(2026, 1, 1);
    DraftSaveResult? result;
    final total = FacebookDraftStore.hardMaxDrafts + 1;
    for (var i = 0; i < total; i++) {
      result = await store.save(
        record(
          'd$i',
          text: 'Draft $i',
          at: base.add(Duration(minutes: i)),
        ),
      );
    }
    final all = store.loadAll();
    expect(all, hasLength(FacebookDraftStore.hardMaxDrafts));
    expect(all.first.id, 'd${total - 1}');
    expect(all.last.id, 'd1');
    expect(result, isA<DraftSavedWithEvictions>());
    final evictions = result as DraftSavedWithEvictions;
    expect(evictions.evicted.map((r) => r.id), ['d0']);
  });

  test('active draft points at the most recent save', () async {
    final store = await makeStore();
    await store.save(record('a'));
    await store.save(record('b'));
    expect(store.activeDraftId, 'b');
    expect(store.loadActive()?.id, 'b');
    await store.setActive('a');
    expect(store.loadActive()?.id, 'a');
  });

  test('delete removes the record and its images', () async {
    final store = await makeStore();
    final source = File('${docs.path}/source.png');
    await source.writeAsBytes([1, 2, 3]);
    final media = await store.importMedia('gone', [
      {'path': source.path},
    ]);
    await store.save(record('gone', media: media));
    final copied = File(media.single['path'] as String);
    expect(copied.existsSync(), isTrue);

    await store.delete('gone');
    expect(store.loadAll(), isEmpty);
    expect(copied.existsSync(), isFalse);
    expect(store.activeDraftId, isNull);
  });

  test(
    'images are copied into app documents and survive source deletion',
    () async {
      final store = await makeStore();
      final source = File('${docs.path}/temp.png');
      await source.writeAsBytes([9, 8, 7]);
      final media = await store.importMedia('keep', [
        {'path': source.path, 'altText': 'Pitch'},
      ]);
      await store.save(record('keep', media: media));
      await source.delete();

      final loaded = store.loadAll().single;
      final copied = File(loaded.media.single['path'] as String);
      expect(copied.existsSync(), isTrue);
      expect(loaded.media.single['altText'], 'Pitch');
    },
  );

  test('duplicate copies text and media under a new id', () async {
    final store = await makeStore();
    final source = File('${docs.path}/temp.png');
    await source.writeAsBytes([4, 5]);
    await store.save(
      record(
        'original',
        text: 'Copy me',
        media: await store.importMedia('original', [
          {'path': source.path},
        ]),
      ),
    );
    final newId = await store.duplicate('original');
    expect(newId, isNotNull);
    final copy = store.loadAll().firstWhere((r) => r.id == newId);
    expect(copy.text, 'Copy me');
    expect(copy.media.single['path'], isNot(contains('original')));
    expect(File(copy.media.single['path'] as String).existsSync(), isTrue);
  });

  test('duplicate preserves workflow and Story configuration', () async {
    final store = await makeStore();
    await store.save(
      FacebookDraftRecord(
        id: 'original',
        text: 'Copy me',
        media: const [],
        pageId: '123',
        pageName: 'Trace',
        mode: 'schedule',
        scheduledAt: DateTime(2026, 5, 1, 9),
        updatedAt: DateTime.now(),
        workflowId: 'wf-1',
        workflowName: 'Matchday',
        publishFeed: false,
        storyEnabled: true,
        storyTitle: 'Kickoff',
      ),
    );
    final newId = await store.duplicate('original');
    final copy = store.loadAll().firstWhere((r) => r.id == newId);
    expect(copy.workflowId, 'wf-1');
    expect(copy.workflowName, 'Matchday');
    expect(copy.publishFeed, isFalse);
    expect(copy.storyEnabled, isTrue);
    expect(copy.storyTitle, 'Kickoff');
  });

  test('v10 single draft key migrates into the store', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      AppConstants.keyFacebookDraft,
      jsonEncode({'text': 'Legacy draft', 'imagePath': '', 'aspect': 'square'}),
    );
    final store = FacebookDraftStore(prefs);
    final id = await store.migrateLegacyDraft();
    expect(id, isNotNull);
    final record = store.loadAll().single;
    expect(record.text, 'Legacy draft');
    expect(prefs.getString(AppConstants.keyFacebookDraft), isNull);
    expect(store.activeDraftId, record.id);
  });

  test('clearAll removes drafts, media and draft prefs', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = FacebookDraftStore(prefs);
    final source = File('${docs.path}/source.png');
    await source.writeAsBytes([5, 5]);
    final media = await store.importMedia('x1', [
      {'path': source.path},
    ]);
    await store.save(record('x1', media: media));
    await store.setActive('x1');
    final copied = File(media.single['path'] as String);
    expect(copied.existsSync(), isTrue);
    expect(store.loadAll(), isNotEmpty);

    await store.clearAll();

    expect(store.loadAll(), isEmpty);
    expect(store.activeDraftId, isNull);
    expect(copied.existsSync(), isFalse);
    expect(prefs.containsKey(AppConstants.keyFacebookDrafts), isFalse);
    expect(prefs.containsKey(AppConstants.keyFacebookActiveDraft), isFalse);
  });
}
