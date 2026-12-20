import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/admin/admin_resources.dart';
import 'package:ruqyahhealing/data/daily_ruqyah_guide.dart';
import 'package:ruqyahhealing/screens/daily_ruqyah_guide_screen.dart';
import 'package:ruqyahhealing/screens/ruqyah_hub_screen.dart';
import 'package:ruqyahhealing/services/firestore_parse.dart';
import 'package:ruqyahhealing/services/ruqyah_api_service.dart';
import 'package:ruqyahhealing/services/ruqyah_topic_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

RuqyahGuideTopic _remote(
  String id, {
  String title = 'Remote',
  List<String> refs = const ['2:255'],
  int? order,
  bool published = true,
}) => RuqyahGuideTopic(
  id: id,
  title: title,
  arabicTitle: '',
  summary: '',
  refs: refs,
  order: order,
  published: published,
);

List<String> _ids(List<RuqyahGuideTopic> topics) =>
    topics.map((t) => t.id).toList();

final _builtInIds = _ids(kDailyRuqyahGuide);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    RuqyahApiService.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  group('a topic document', () {
    test('reads every field', () {
      final t = RuqyahGuideTopic.fromMap({
        'title': 'Morning adhkar',
        'arabic_title': 'أذكار الصباح',
        'summary': 'Start the day protected.',
        'refs': ['2:255', 'Sahih Muslim 2186'],
        'order': 15,
        'published': true,
      }, 'morning');
      expect(t.id, 'morning');
      expect(t.title, 'Morning adhkar');
      expect(t.arabicTitle, 'أذكار الصباح');
      expect(t.summary, 'Start the day protected.');
      expect(t.refs, ['2:255', 'Sahih Muslim 2186']);
      expect(t.order, 15);
      expect(t.published, isTrue);
    });

    test('drops references the app cannot open, keeps the rest', () {
      final t = RuqyahGuideTopic.fromMap({
        'title': 'Mixed',
        'refs': ['2:255', 'Some unknown dua', 42, ' 9:14 '],
      }, 'mixed');
      expect(t.refs, ['2:255', '9:14']);
      expect(t.order, isNull);
      expect(t.published, isTrue);
    });

    test('a published topic needs a title and a verse', () {
      expect(
        () => RuqyahGuideTopic.fromMap({
          'refs': ['2:255'],
        }, 'x'),
        throwsFormatException,
      );
      expect(
        () => RuqyahGuideTopic.fromMap({
          'title': 'Empty',
          'refs': ['nope'],
        }, 'x'),
        throwsFormatException,
      );
    });

    test('an unpublished document only needs its id (it hides a topic)', () {
      final t = RuqyahGuideTopic.fromMap({'published': false}, 'sihr');
      expect(t.published, isFalse);
    });

    test('a bad document is skipped, not the whole snapshot', () {
      final topics = parseDocs<RuqyahGuideTopic>([
        (
          id: 'good',
          data: {
            'title': 'Good',
            'refs': ['2:255'],
          },
        ),
        (
          id: 'bad',
          data: {
            'refs': ['2:255'],
          },
        ),
      ], RuqyahGuideTopic.fromMap);
      expect(_ids(topics), ['good']);
    });
  });

  group('merging with the built-in topics', () {
    test('no documents: the built-in guide, in its order', () {
      expect(_ids(mergeGuideTopics(kDailyRuqyahGuide, [])), _builtInIds);
    });

    test('a document with a built-in id replaces that topic in place', () {
      final merged = mergeGuideTopics(kDailyRuqyahGuide, [
        _remote('shifa', title: 'Shifa (edited)'),
      ]);
      expect(_ids(merged), _builtInIds);
      expect(merged.firstWhere((t) => t.id == 'shifa').title, 'Shifa (edited)');
    });

    test('unpublished hides a built-in topic', () {
      final merged = mergeGuideTopics(kDailyRuqyahGuide, [
        _remote('sihr', published: false),
      ]);
      expect(_ids(merged), [..._builtInIds]..remove('sihr'));
    });

    test('a new topic goes where its order puts it, or last', () {
      final merged = mergeGuideTopics(kDailyRuqyahGuide, [
        _remote('morning', order: 15),
        _remote('extra'),
        _remote('draft', published: false),
      ]);
      // Built-ins sit at 10, 20, 30…: 15 falls between the first two.
      expect(_ids(merged).take(3), ['complete', 'morning', 'protection']);
      expect(_ids(merged).last, 'extra');
      expect(_ids(merged), isNot(contains('draft')));
    });
  });

  group('the topic source', () {
    test('shows the built-ins first, then the merged guide', () async {
      final source = RuqyahTopicSource(
        remote: () => Stream.value([_remote('morning', order: 15)]),
      );
      final emitted = await source.topics().toList();
      expect(emitted.length, 2);
      expect(_ids(emitted.first), _builtInIds);
      expect(_ids(emitted.last), contains('morning'));
    });

    test('Firebase unavailable: just the built-ins', () async {
      final source = RuqyahTopicSource(
        remote: () => throw StateError('no Firebase app'),
      );
      final emitted = await source.topics().toList();
      expect(emitted.map(_ids), [_builtInIds]);
    });

    test('an error after data keeps the last guide shown', () async {
      final remote = StreamController<List<RuqyahGuideTopic>>();
      final source = RuqyahTopicSource(remote: () => remote.stream);
      final emitted = <List<String>>[];
      final done = source.topics().map(_ids).forEach(emitted.add);
      remote.add([_remote('morning')]);
      remote.addError(const SocketException('offline'));
      await remote.close();
      await done;
      expect(emitted.last, contains('morning'));
    });
  });

  test('the in-app admin edits the same topics collection', () {
    final r = kAdminResources.firstWhere((r) => r.key == 'ruqyah_topics');
    expect(r.collection, 'ruqyah_topics');
    expect(r.sortKey, 'order');
    final fields = {for (final f in r.fields) f.key: f.type};
    expect(fields, {
      'title': AdminFieldType.text,
      'arabic_title': AdminFieldType.text,
      'summary': AdminFieldType.multiline,
      'refs': AdminFieldType.list,
      'order': AdminFieldType.integer,
      'published': AdminFieldType.boolean,
    });
  });

  group('the admin API agrees with the app', () {
    // The API checks topics against copies of these lists.
    final api = File('admin/api/src/resources/ruqyah-refs.ts')
        .readAsStringSync();
    List<String> list(String name) {
      final body = RegExp('export const $name = \\[([^\\]]*)\\]')
          .firstMatch(api)![1]!;
      return [
        // "…" or '…', so an apostrophe inside double quotes stays.
        for (final m in RegExp("\"([^\"]*)\"|'([^']*)'").allMatches(body))
          m[1] ?? m[2]!,
      ];
    }

    test('same built-in topic ids', () {
      expect(list('BUILT_IN_TOPIC_IDS'), _builtInIds);
    });

    test('same duas', () {
      expect(
        list('DUA_REFS').toSet(),
        RuqyahApiService.getAllDuas().map((d) => d.ref).toSet(),
      );
    });
  });

  group('screens', () {
    late RuqyahTopicSource original;

    setUp(() {
      original = RuqyahTopicSource.instance;
      RuqyahTopicSource.instance = RuqyahTopicSource(
        remote: () => Stream.value([
          _remote('morning', title: 'Morning adhkar', order: 5),
          _remote('sihr', published: false),
        ]),
      );
    });

    tearDown(() => RuqyahTopicSource.instance = original);

    testWidgets('the guide shows topics from the admin site', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        const MaterialApp(home: DailyRuqyahGuideScreen()),
      );
      await _settle(tester);
      expect(find.text('Morning adhkar'), findsOneWidget);
      expect(find.text('Sihr (Magic)'), findsNothing);
    });

    testWidgets('the hub card counts the merged guide', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(const MaterialApp(home: RuqyahHubScreen()));
      await _settle(tester);
      await tester.scrollUntilVisible(
        find.text('Daily Ruqyah Guide'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      // One added, one hidden: the same count as the built-in guide.
      expect(
        find.text('${kDailyRuqyahGuide.length} topics • Read & listen'),
        findsOneWidget,
      );
    });
  });
}
