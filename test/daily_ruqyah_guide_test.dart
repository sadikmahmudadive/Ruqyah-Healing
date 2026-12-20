import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:ruqyahhealing/data/daily_ruqyah_guide.dart';
import 'package:ruqyahhealing/screens/daily_ruqyah_guide_screen.dart';
import 'package:ruqyahhealing/screens/full_audio_player_screen.dart';
import 'package:ruqyahhealing/screens/ruqyah_hub_screen.dart';
import 'package:ruqyahhealing/services/recitation_downloads.dart';
import 'package:ruqyahhealing/services/recitation_playback.dart';
import 'package:ruqyahhealing/services/ruqyah_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_just_audio.dart';

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _shifaRefs = ['9:14', '10:57', '16:69', '17:82', '26:80', '41:44'];
const _sakinahRefs = ['2:248', '9:26', '9:40', '48:4', '48:18', '48:26'];
const _provisionRefs = [
  '65:2',
  '65:3',
  '94:5',
  '94:6',
  '71:10',
  '71:11',
  '71:12',
];
const _familyRefs = ['25:74', '3:38', '21:89'];

/// Topics whose verses come from the API on first open.
const _fetchedTopics = {'shifa', 'sakinah', 'provision', 'family'};

/// alquran.cloud's answer for one ayah, in the four editions the app asks for.
http.Response _ayahResponse(int surah, int number) {
  Map<String, Object> edition(String id, String key, String value) => {
    'number': number,
    key: value,
    'edition': {'identifier': id},
    'surah': {'number': surah, 'englishName': 'Surah $surah'},
    'numberInSurah': number,
  };
  return http.Response(
    json.encode({
      'code': 200,
      'data': [
        edition('quran-uthmani', 'text', 'arabic $surah:$number'),
        edition('en.transliteration', 'text', 'translit $surah:$number'),
        edition('en.sahih', 'text', 'meaning $surah:$number'),
        edition(
          'ar.alafasy',
          'audio',
          'https://cdn.example/$surah/$number.mp3',
        ),
      ],
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

/// Answers every ayah request, counting them.
MockClient _quranApi(List<String> asked) => MockClient((request) async {
  final ref = RegExp(r'/v1/ayah/(\d+):(\d+)/').firstMatch(request.url.path);
  if (ref == null) return http.Response('Not Found', 404);
  asked.add('${ref[1]}:${ref[2]}');
  return _ayahResponse(int.parse(ref[1]!), int.parse(ref[2]!));
});

/// No connection.
final _offline = MockClient(
  (_) async => throw const SocketException('offline'),
);

RuqyahGuideTopic _topic(String id) =>
    kDailyRuqyahGuide.firstWhere((t) => t.id == id);

void main() {
  setUp(() {
    RuqyahApiService.resetForTest();
    SharedPreferences.setMockInitialValues({});
  });

  group('guide topics', () {
    test('every topic but the fetched ones opens offline', () async {
      for (final topic in kDailyRuqyahGuide) {
        if (_fetchedTopics.contains(topic.id)) {
          expect(topic.isReady, isFalse, reason: topic.title);
          continue;
        }
        expect(topic.isReady, isTrue, reason: topic.title);
        final content = await topic.load(client: _offline);
        expect(content.ayahs.map((a) => a.ref).toList(), topic.refs);
      }
    });

    test('covers the everyday ruqyah needs', () {
      final titles = kDailyRuqyahGuide.map((t) => t.title).toList();
      expect(titles, [
        'Complete Ruqyah',
        'Daily Protection',
        'Evil Eye & Envy',
        'Sihr (Magic)',
        'Jinn & Waswas',
        'Healing Verses (Shifa)',
        'Tranquility (Sakinah)',
        'Illness & Pain',
        'Distress & Relief',
        'Provision & Ease',
        'Family & Children',
      ]);
    });

    test('fetched topics hold their chosen verses', () {
      expect(_topic('shifa').refs, _shifaRefs);
      expect(_topic('sakinah').refs, _sakinahRefs);
      expect(_topic('provision').refs, _provisionRefs);
      expect(_topic('family').refs, _familyRefs);
      expect(_topic('shifa').countLabel, '6 verses');
    });

    test('each topic plays as its own track', () {
      final ids = kDailyRuqyahGuide.map((t) => t.trackId).toSet();
      expect(ids.length, kDailyRuqyahGuide.length);
      expect(ids.every((id) => id.startsWith('guide_')), isTrue);
    });

    test('findByRef finds ayahs and duas, and misses unknown refs', () {
      expect(RuqyahApiService.findByRef('2:255')?.surahName, 'Al-Baqarah');
      expect(RuqyahApiService.findByRef('Sahih Muslim 2186'), isNotNull);
      expect(RuqyahApiService.findByRef('99:1'), isNull);
    });
  });

  group('resolveRefs', () {
    test('uses the app\'s own verses without the network', () async {
      final asked = <String>[];
      final ayahs = await RuqyahApiService.resolveRefs([
        '2:255',
        'Sahih Muslim 2186',
      ], client: _quranApi(asked));
      expect(ayahs.map((a) => a.ref), ['2:255', 'Sahih Muslim 2186']);
      expect(asked, isEmpty);
    });

    test('fetches only the missing verses, in the order asked', () async {
      final asked = <String>[];
      final ayahs = await RuqyahApiService.resolveRefs([
        '1:1',
        '17:82',
        '10:57',
      ], client: _quranApi(asked));
      expect(ayahs.map((a) => a.ref), ['1:1', '17:82', '10:57']);
      expect(asked.toSet(), {'17:82', '10:57'});
      expect(ayahs[1].meaning, 'meaning 17:82');
    });

    test('keeps fetched verses on the phone for offline use', () async {
      await RuqyahApiService.resolveRefs(_shifaRefs, client: _quranApi([]));

      RuqyahApiService.resetForTest(); // as after an app restart
      final ayahs = await RuqyahApiService.resolveRefs(
        _shifaRefs,
        client: _offline,
      );
      expect(ayahs.map((a) => a.ref), _shifaRefs);
      expect(ayahs.first.arabic, 'arabic 9:14');
    });

    test('offline and never fetched: says which verses are missing', () async {
      await expectLater(
        RuqyahApiService.resolveRefs(['1:1', '48:4'], client: _offline),
        throwsA(
          isA<MissingVersesException>().having((e) => e.refs, 'refs', ['48:4']),
        ),
      );
    });
  });

  group('guide screens', () {
    late RecitationDownloads originalDownloads;
    late Directory store;

    setUp(() {
      originalDownloads = RecitationDownloads.instance;
      store = Directory.systemTemp.createTempSync('guide_store');
      RecitationDownloads.instance = RecitationDownloads(
        folder: () async => store,
      );
      JustAudioPlatform.instance = FakeJustAudio();
      SharedPreferences.setMockInitialValues({});
    });

    tearDown(() async {
      RecitationPlayback.instance.stop();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      RecitationDownloads.instance = originalDownloads;
      store.deleteSync(recursive: true);
    });

    void tallScreen(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
    }

    testWidgets('guide lists every topic', (tester) async {
      tallScreen(tester);
      await tester.pumpWidget(
        const MaterialApp(home: DailyRuqyahGuideScreen()),
      );
      await _settle(tester);
      for (final topic in kDailyRuqyahGuide) {
        await tester.scrollUntilVisible(
          find.text(topic.title),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(topic.title), findsOneWidget);
      }
    });

    testWidgets('tapping a topic opens its verses in the reader, paused', (
      tester,
    ) async {
      tallScreen(tester);
      await tester.pumpWidget(
        const MaterialApp(home: DailyRuqyahGuideScreen()),
      );
      await _settle(tester);
      final topic = kDailyRuqyahGuide[2];
      await tester.scrollUntilVisible(
        find.text(topic.title),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(topic.title));
      await _settle(tester);

      final player = tester.widget<FullAudioPlayerScreen>(
        find.byType(FullAudioPlayerScreen),
      );
      expect(player.customContent?.id, topic.trackId);
      expect(player.customContent?.ayahs.length, topic.refs.length);
      expect(player.autoplay, isFalse);
    });

    testWidgets('a Sakinah tap fetches its verses, then opens them', (
      tester,
    ) async {
      tallScreen(tester);
      final asked = <String>[];
      await tester.pumpWidget(
        MaterialApp(home: DailyRuqyahGuideScreen(client: _quranApi(asked))),
      );
      await _settle(tester);
      final topic = _topic('sakinah');
      await tester.scrollUntilVisible(
        find.text(topic.title),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.runAsync(() async {
        await tester.tap(find.text(topic.title));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await _settle(tester);

      final player = tester.widget<FullAudioPlayerScreen>(
        find.byType(FullAudioPlayerScreen),
      );
      expect(player.customContent?.ayahs.map((a) => a.ref), _sakinahRefs);
      expect(asked.toSet(), _sakinahRefs.toSet());
    });

    testWidgets('offline Shifa tap says so and stays on the guide', (
      tester,
    ) async {
      tallScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: DailyRuqyahGuideScreen(client: _offline)),
      );
      await _settle(tester);
      final topic = _topic('shifa');
      await tester.scrollUntilVisible(
        find.text(topic.title),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.runAsync(() async {
        await tester.tap(find.text(topic.title));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await _settle(tester);

      expect(find.byType(FullAudioPlayerScreen), findsNothing);
      expect(find.textContaining('connect to the internet'), findsOneWidget);
      // AppToast's own timer.
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('hub card opens the guide instead of a fake download', (
      tester,
    ) async {
      tallScreen(tester);
      await tester.pumpWidget(const MaterialApp(home: RuqyahHubScreen()));
      await _settle(tester);
      final card = find.text('Daily Ruqyah Guide');
      await tester.scrollUntilVisible(
        card,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _settle(tester);

      expect(find.textContaining('15 pages'), findsNothing);
      expect(find.byIcon(Icons.download_rounded), findsNothing);
      expect(
        find.text('${kDailyRuqyahGuide.length} topics • Read & listen'),
        findsOneWidget,
      );

      await tester.tap(card);
      await _settle(tester);
      expect(find.byType(DailyRuqyahGuideScreen), findsOneWidget);
    });
  });
}
