import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:ruqyahhealing/models/recitation.dart';
import 'package:ruqyahhealing/screens/daily_ruqyah_guide_screen.dart';
import 'package:ruqyahhealing/screens/full_audio_player_screen.dart';
import 'package:ruqyahhealing/services/recitation_downloads.dart';
import 'package:ruqyahhealing/services/recitation_playback.dart';
import 'package:ruqyahhealing/services/recitation_player_controller.dart';
import 'package:ruqyahhealing/services/ruqyah_api_service.dart';
import 'package:ruqyahhealing/services/verse_bookmarks.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_just_audio.dart';

Ayah _ayah(int n) => Ayah(
  surah: 1,
  number: n,
  surahName: 'Al-Fatihah',
  arabic: 'a$n',
  transliteration: 't$n',
  meaning: 'm$n',
);

final _content = RecitationContent(
  id: 'test_repeat',
  title: 'Test',
  ayahs: [_ayah(1), _ayah(2), _ayah(3)],
);

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<void> _pumpAudio(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
  }
}

/// The drawn style of the verse text [arabic].
TextStyle? _drawn(WidgetTester tester, String arabic) =>
    tester.renderObject<RenderParagraph>(find.text(arabic)).text.style;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  readerTests();
  late FakeJustAudio fake;
  late RecitationPlayerController c;

  setUp(() async {
    fake = FakeJustAudio();
    JustAudioPlatform.instance = fake;
    c = RecitationPlayerController(_content, player: AudioPlayer());
    await c.init(autoplay: false);
    await _settle();
  });

  tearDown(() async {
    c.dispose();
    await _settle();
  });

  group('repeat each verse', () {
    test('is off by default: verses play once', () async {
      expect(c.repeatEach, 1);
      fake.players.last.finishAyah();
      await _settle();
      expect(c.index, 1);
    });

    test('×3 plays a verse three times before moving on', () async {
      c.setRepeatEach(3);
      final p = fake.players.last;

      p.finishAyah(); // 1st play of ayah 1 ends
      await _settle();
      expect(c.index, 0);
      expect(c.repeatsDone, 1);
      expect(p.index, 0, reason: 'sent back to the start of ayah 1');

      p.finishAyah(); // 2nd ends
      await _settle();
      expect(c.index, 0);
      expect(c.repeatsDone, 2);

      p.finishAyah(); // 3rd ends: on to ayah 2
      await _settle();
      expect(c.index, 1);
      expect(c.repeatsDone, 0);
    });

    test('jumping to a verse starts its count afresh', () async {
      c.setRepeatEach(3);
      final p = fake.players.last;
      p.finishAyah();
      await _settle();
      expect(c.repeatsDone, 1);

      await c.playAyah(2);
      await _settle();
      expect(c.index, 2, reason: 'a jump is not undone');
      expect(c.repeatsDone, 0);
    });

    test('the last verse repeats too', () async {
      c.setRepeatEach(3);
      await c.playAyah(2);
      await _settle();
      final p = fake.players.last;

      p.finishAll();
      await _settle();
      expect(c.index, 2);
      expect(c.repeatsDone, 1);
      expect(p.seekLog.last, (2, Duration.zero));
    });

    test('only Off, ×3 and ×7 are offered', () {
      expect(RecitationPlayerController.repeatChoices, [1, 3, 7]);
    });
  });
}

void readerTests() {
  group('reader', () {
    late RecitationDownloads originalDownloads;
    late Directory store;

    setUp(() {
      originalDownloads = RecitationDownloads.instance;
      store = Directory.systemTemp.createTempSync('reader_store');
      RecitationDownloads.instance = RecitationDownloads(
        folder: () async => store,
      );
      JustAudioPlatform.instance = FakeJustAudio();
      SharedPreferences.setMockInitialValues({});
      RuqyahApiService.resetForTest();
    });

    tearDown(() async {
      RecitationPlayback.instance.stop();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      RecitationDownloads.instance = originalDownloads;
      store.deleteSync(recursive: true);
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: FullAudioPlayerScreen(
            trackId: _content.id,
            customContent: _content,
            autoplay: false,
          ),
        ),
      );
      await _pumpAudio(tester);
    }

    Future<void> finish(WidgetTester tester) async {
      RecitationPlayback.instance.stop();
      await _pumpAudio(tester);
    }

    Future<void> openMore(WidgetTester tester) async {
      await tester.tap(find.byTooltip('More'));
      await _pumpAudio(tester);
    }

    testWidgets('Arabic is set in the bundled Quran font', (tester) async {
      await open(tester);
      expect(_drawn(tester, 'a1')?.fontFamily, 'AmiriQuran');
      expect(_drawn(tester, 'a2')?.fontFamily, 'AmiriQuran');
      await finish(tester);
    });

    testWidgets('Large text enlarges the Arabic and is remembered', (
      tester,
    ) async {
      await open(tester);
      final before = _drawn(tester, 'a1')!.fontSize!;
      await openMore(tester);
      expect(find.text('ARABIC TEXT SIZE'), findsOneWidget);
      await tester.tap(find.text('Large'));
      await _pumpAudio(tester);

      expect(_drawn(tester, 'a1')!.fontSize, closeTo(before * 1.2, 0.01));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble('recitation_arabic_scale'), 1.2);
      await finish(tester);
    });

    testWidgets('a saved text size applies when the reader opens', (
      tester,
    ) async {
      await open(tester);
      final normal = _drawn(tester, 'a2')!.fontSize!;
      await finish(tester);

      SharedPreferences.setMockInitialValues({'recitation_arabic_scale': 1.4});
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      expect(_drawn(tester, 'a2')!.fontSize, closeTo(normal * 1.4, 0.01));
      await finish(tester);
    });

    testWidgets('Repeat each verse ×3 reaches the player', (tester) async {
      await open(tester);
      await openMore(tester);
      expect(find.text('REPEAT EACH VERSE'), findsOneWidget);
      await tester.tap(find.text('3×'));
      await _pumpAudio(tester);
      expect(RecitationPlayback.instance.controller!.repeatEach, 3);
      await finish(tester);
    });

    testWidgets('a verse can be bookmarked and unbookmarked', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Bookmark verse').first);
      await _pumpAudio(tester);
      expect(await VerseBookmarks.load(), ['1:1']);
      expect(find.byTooltip('Remove bookmark'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove bookmark'));
      await _pumpAudio(tester);
      expect(await VerseBookmarks.load(), isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await finish(tester);
    });

    testWidgets('the guide lists bookmarks and opens them', (tester) async {
      SharedPreferences.setMockInitialValues({
        'bookmarked_verses': ['2:255', 'Sahih Muslim 2186'],
      });
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        const MaterialApp(home: DailyRuqyahGuideScreen()),
      );
      await _pumpAudio(tester);

      expect(find.text('Bookmarked verses'), findsOneWidget);
      expect(find.text('1 verse • 1 dua'), findsOneWidget);
      await tester.tap(find.text('Bookmarked verses'));
      await _pumpAudio(tester);

      final player = tester.widget<FullAudioPlayerScreen>(
        find.byType(FullAudioPlayerScreen),
      );
      expect(player.customContent?.ayahs.map((a) => a.ref), [
        '2:255',
        'Sahih Muslim 2186',
      ]);
      await finish(tester);
    });

    testWidgets('no bookmarks, no bookmarks card', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: DailyRuqyahGuideScreen()),
      );
      await _pumpAudio(tester);
      expect(find.text('Bookmarked verses'), findsNothing);
    });
  });
}
