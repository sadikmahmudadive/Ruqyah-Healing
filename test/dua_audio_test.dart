import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:ruqyahhealing/models/recitation.dart';
import 'package:ruqyahhealing/screens/full_audio_player_screen.dart';
import 'package:ruqyahhealing/services/recitation_downloads.dart';
import 'package:ruqyahhealing/services/recitation_playback.dart';
import 'package:ruqyahhealing/services/recitation_player_controller.dart';
import 'package:ruqyahhealing/services/ruqyah_api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_just_audio.dart';

/// Hisn al-Muslim (hisnmuslim.com) recordings, matched to the app's duas by
/// their Arabic text.
const _recorded = {
  'Sahih Muslim 2202': 243, // pain
  'Sunan Abi Dawood 5088': 86, // nothing harms with His name
  'Sahih Muslim 2708': 216, // refuge in His perfect words
  "Jami' at-Tirmidhi 2083": 148, // for the sick, 7 times
  'Sahih Al-Bukhari 6345': 122, // relief in calamity
  'Sahih Al-Bukhari 3371': 146, // evil eye, as said over Hasan and Husayn
};

/// No recording of the app's wording: read along instead.
const _textOnly = [
  'Sahih Muslim 2186', // Jibril's ruqyah
  'Sahih Al-Bukhari 5743', // Lord of mankind, remove the harm
];

Ayah _dua(String ref) => RuqyahApiService.findByRef(ref)!;

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // just_audio copies an asset to a temp file before playing it.
  late Directory tempDir;
  setUp(() {
    RuqyahApiService.resetForTest();
    SharedPreferences.setMockInitialValues({});
    tempDir = Directory.systemTemp.createTempSync('dua_tmp');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('dua audio', () {
    test('recorded duas stream from Hisn al-Muslim over https', () {
      _recorded.forEach((ref, id) {
        expect(
          _dua(ref).audioUrl,
          'https://www.hisnmuslim.com/audio/ar/$id.mp3',
          reason: ref,
        );
        expect(_dua(ref).hasAudio, isTrue);
      });
    });

    test('duas with no recording have no audio address at all', () {
      for (final ref in _textOnly) {
        expect(_dua(ref).hasAudio, isFalse, reason: ref);
        expect(_dua(ref).audioUrl, isEmpty, reason: ref);
        expect(_dua(ref).playbackUrl, isEmpty, reason: 'not Al-Fatihah');
      }
    });

    test('every dua is either recorded or read along', () {
      final refs = RuqyahApiService.getAllDuas().map((d) => d.ref).toSet();
      expect(refs, {..._recorded.keys, ..._textOnly});
    });

    test('the evil-eye dua shows the wording its recording says', () {
      final d = _dua('Sahih Al-Bukhari 3371');
      expect(d.arabic, contains('أُعِيذُكُمَا'));
      expect(d.arabic, isNot(contains('أَعُوذُ')));
      expect(d.transliteration, startsWith("U'idhukuma"));
    });

    test('nothing still points at the dead quran_dua files', () {
      for (final d in RuqyahApiService.getAllDuas()) {
        expect(d.audioUrl, isNot(contains('quran_dua')), reason: d.ref);
      }
    });

    test('reading time grows with the dua and stays sensible', () {
      final short = _dua('Sahih Al-Bukhari 5743').readAlongTime;
      final long = _dua('Sahih Muslim 2186').readAlongTime;
      expect(long, greaterThan(short));
      for (final ref in _textOnly) {
        final t = _dua(ref).readAlongTime;
        expect(t.inSeconds, inInclusiveRange(5, 40), reason: ref);
      }
    });
  });

  group('playing a text-only dua', () {
    test('it is a silence of its reading time, not another recording',
        () async {
      final fake = FakeJustAudio();
      JustAudioPlatform.instance = fake;
      final jibril = _dua('Sahih Muslim 2186');
      final content = RecitationContent(
        id: 'mixed',
        title: 'Mixed',
        ayahs: [_dua('2:255'), jibril],
      );
      final c = RecitationPlayerController(content, player: AudioPlayer());
      await c.init(autoplay: false);
      await _settle();

      final children = (fake.players.last.lastLoad!.audioSourceMessage
              as ConcatenatingAudioSourceMessage)
          .children;
      expect(children[0], isA<UriAudioSourceMessage>());
      expect(
        (children[0] as UriAudioSourceMessage).uri,
        'https://everyayah.com/data/Alafasy_128kbps/002255.mp3',
      );
      // A quiet stretch clipped from a bundled silent file: unlike
      // SilenceAudioSource, a clip keeps its MediaItem on the way to the
      // player, which just_audio_background insists on.
      expect(children[1], isA<ClippingAudioSourceMessage>());
      final clip = children[1] as ClippingAudioSourceMessage;
      expect(clip.end, jibril.readAlongTime);
      expect(clip.child.uri, contains('silence'));
      expect(clip.tag, isA<MediaItem>());
      c.dispose();
      await _settle();
    });

    // Recording 146 opens with the narrator ("The Messenger of Allah used to
    // seek protection for Hasan and Husayn"), which the reader doesn't show.
    for (final saved in [false, true]) {
      test('the evil-eye recording starts at the dua '
          '(${saved ? 'saved copy' : 'streamed'})', () async {
        final fake = FakeJustAudio();
        JustAudioPlatform.instance = fake;
        final evilEye = _dua('Sahih Al-Bukhari 3371');
        final file = File('${tempDir.path}/146.mp3')..writeAsBytesSync([0]);
        final c = RecitationPlayerController(
          RecitationContent(
            id: 'eye',
            title: 'Eye',
            ayahs: [evilEye, _dua('2:255')],
          ),
          player: AudioPlayer(),
          localPath: (_) async => saved ? file.path : null,
        );
        await c.init(autoplay: false);
        await _settle();

        final children = (fake.players.last.lastLoad!.audioSourceMessage
                as ConcatenatingAudioSourceMessage)
            .children;
        expect(children[0], isA<ClippingAudioSourceMessage>());
        final clip = children[0] as ClippingAudioSourceMessage;
        expect(clip.start, evilEye.audioStart);
        expect(clip.start, greaterThan(const Duration(seconds: 12)));
        expect(clip.end, isNull, reason: 'plays to the end of the file');
        expect(clip.tag, isA<MediaItem>());
        expect(
          clip.child.uri,
          saved ? startsWith('file:') : evilEye.audioUrl,
        );
        expect(
          children[1],
          isA<UriAudioSourceMessage>(),
          reason: 'other recordings play whole',
        );
        c.dispose();
        await _settle();
      });
    }

    test('recordings that open with a title start after it', () {
      // Milliseconds, each inside the pause before the words shown.
      const starts = {
        'Sahih Al-Bukhari 3371': 12700,
        'Sahih Muslim 2708': 7100,
        'Sahih Al-Bukhari 6345': 5500,
      };
      for (final d in RuqyahApiService.getAllDuas()) {
        expect(
          d.audioStart.inMilliseconds,
          starts[d.ref] ?? 0,
          reason: d.ref,
        );
      }
    });

    test('the start point survives being saved and read back', () {
      final d = _dua('Sahih Al-Bukhari 3371');
      expect(Ayah.fromJson(d.toJson()).audioStart, d.audioStart);
      final plain = _dua('2:255');
      expect(Ayah.fromJson(plain.toJson()).audioStart, Duration.zero);
    });

    test('every dua reaches the player with a MediaItem tag', () async {
      final fake = FakeJustAudio();
      JustAudioPlatform.instance = fake;
      final content = RecitationContent(
        id: 'all_duas',
        title: 'All duas',
        ayahs: RuqyahApiService.getAllDuas(),
      );
      final c = RecitationPlayerController(content, player: AudioPlayer());
      await c.init(autoplay: false);
      await _settle();

      final children = (fake.players.last.lastLoad!.audioSourceMessage
              as ConcatenatingAudioSourceMessage)
          .children
          .cast<IndexedAudioSourceMessage>();
      // The pain dua is 13 clips, the dua for the sick 7, no-harm 3.
      expect(children, hasLength(content.ayahs.length + 12 + 6 + 2));
      for (final m in children) {
        expect(m.tag, isA<MediaItem>(), reason: m.runtimeType.toString());
      }
      c.dispose();
      await _settle();
    });

    test('the bundled silence outlasts the longest reading time', () {
      final f = File('assets/audio/silence_45s.mp3');
      expect(f.existsSync(), isTrue);
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains('- assets/audio/'),
      );
      for (final d in RuqyahApiService.getAllDuas()) {
        expect(d.readAlongTime.inSeconds, lessThan(45), reason: d.ref);
      }
    });

    test('offline download skips duas with no recording', () async {
      final tmp = Directory.systemTemp.createTempSync('dua_dl');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final d = RecitationDownloads(folder: () async => tmp);
      final content = RecitationContent(
        id: 'mixed',
        title: 'Mixed',
        ayahs: [_dua('Sahih Muslim 2202'), _dua('Sahih Muslim 2186')],
      );
      expect((await d.status(content)).total, 1);
    });
  });

  // Recording 243 speaks instructions before each half of the dua, so only
  // "Bismillah" (3 times, a short pause after each) and "A'udhu billahi..."
  // (7 times) are played: 13 clips, one dua.
  group('the pain dua, cut into parts', () {
    late FakeJustAudio fake;
    late RecitationPlayerController c;
    FakePlayer player() => fake.players.last;
    const clips = 13;

    /// Plays [n] clips to their ends.
    Future<void> finish(int n) async {
      for (var i = 0; i < n; i++) {
        player().finishAyah();
        await _settle();
      }
    }

    Future<void> load(List<String> refs) async {
      fake = FakeJustAudio();
      JustAudioPlatform.instance = fake;
      c = RecitationPlayerController(
        RecitationContent(
          id: 'cut',
          title: 'Cut',
          ayahs: [for (final r in refs) _dua(r)],
        ),
        player: AudioPlayer(),
      );
      await c.init(autoplay: false);
      await _settle();
    }

    setUp(
      () => load([
        '2:255',
        'Sahih Muslim 2202',
        'Sahih Muslim 2708',
      ]),
    );
    tearDown(() async {
      c.dispose();
      await _settle();
    });

    test('says Bismillah 3 times and the rest 7 times', () {
      final children = (player().lastLoad!.audioSourceMessage
              as ConcatenatingAudioSourceMessage)
          .children;
      expect(children, hasLength(clips + 2));
      final parts = children
          .sublist(1, clips + 1)
          .cast<ClippingAudioSourceMessage>();
      const bismillah = (8860, 9850);
      const pause = (11000, 11550);
      const audhu = (13750, 19800);
      expect(
        [
          for (final p in parts)
            (p.start!.inMilliseconds, p.end!.inMilliseconds),
        ],
        [
          for (var i = 0; i < 3; i++) ...[bismillah, pause],
          for (var i = 0; i < 7; i++) audhu,
        ],
      );
      final tags = [for (final p in parts) p.tag as MediaItem];
      expect({for (final t in tags) t.id}, hasLength(clips));
      expect({for (final t in tags) t.title}, hasLength(1));
      expect({for (final p in parts) p.child.uri}, hasLength(1));
    });

    test('stays on the dua from one part to the next, then moves on',
        () async {
      await finish(1);
      expect(c.index, 1);
      var last = c.position.value;
      for (var i = 1; i < clips; i++) {
        await finish(1);
        expect(c.index, 1, reason: 'clip ${i + 1} of the same dua');
        expect(c.position.value, greaterThan(last));
        last = c.position.value;
      }
      await finish(1);
      expect(c.index, 2);
      expect(c.position.value, Duration.zero);
    });

    test('jumping reaches the right dua on both sides of it', () async {
      await c.playAyah(2);
      await _settle();
      expect(player().index, clips + 1);
      expect(c.index, 2);
      await c.playAyah(1);
      await _settle();
      expect(player().seekLog.last, (1, Duration.zero));
      expect(c.index, 1);
    });

    test('ignores "repeat each verse", which still works around it', () async {
      c.setRepeatEach(3);
      await finish(1);
      expect((c.index, c.repeatsDone), (0, 1), reason: 'the dua before it');
      await finish(2);
      expect(c.index, 1);
      await finish(clips);
      expect((c.index, c.repeatsDone), (2, 0), reason: 'said once through');
      player().finishAll();
      await _settle();
      expect((c.index, c.repeatsDone), (2, 1), reason: 'the dua after it');
    });

    test('ignores it as the last item too',
        () async {
      c.dispose();
      await load(['2:255', 'Sahih Muslim 2202']);
      c.setRepeatEach(3);
      await c.playAyah(1);
      await _settle();
      await finish(clips - 1);
      player().finishAll();
      await _settle();
      expect((c.index, c.repeatsDone), (0, 0), reason: 'finished');
      expect(player().playing, isFalse);
    });

    test('the dua for the sick is said 7 times, without "seven times"', () {
      final d = _dua("Jami' at-Tirmidhi 2083");
      expect(
        [
          for (final p in d.audioParts)
            (p.start.inMilliseconds, p.end.inMilliseconds),
        ],
        List.filled(7, (700, 6100)),
      );
    });

    test('the no-harm dua is said 3 times, without "three times"', () {
      final d = _dua('Sunan Abi Dawood 5088');
      expect(
        [
          for (final p in d.audioParts)
            (p.start.inMilliseconds, p.end.inMilliseconds),
        ],
        List.filled(3, (300, 9100)),
      );
      expect(d.surahName, endsWith('(3 Times)'));
    });

    test('only the duas said a set number of times repeat themselves', () {
      expect(
        [
          for (final d in RuqyahApiService.getAllDuas())
            if (d.hasOwnRepeats) d.ref,
        ],
        [
          'Sahih Muslim 2202',
          'Sunan Abi Dawood 5088',
          "Jami' at-Tirmidhi 2083",
        ],
      );
    });

    test('dragging to its middle lands inside the right clip', () async {
      // Half of 3 x (0.99 + 0.55) + 7 x 6.05 s is 23.485 s: past the first
      // three "A'udhu billahi", 0.715 s into the fourth.
      await c.seekToOverall(1.5 / 3);
      await _settle();
      expect(player().seekLog.last, (10, const Duration(milliseconds: 715)));
      expect(c.index, 1);
    });

    // The lock screen talks to the engine directly, one clip at a time.
    Future<void> lockScreen(int by) async {
      await player().seek(
        SeekRequest(position: Duration.zero, index: player().index + by),
      );
      await _settle();
    }

    test('lock-screen next leaves the dua', () async {
      await c.playAyah(1);
      await _settle();
      await finish(6); // on the first "A'udhu billahi"
      expect(player().index, 7);
      await lockScreen(1);
      expect(c.index, 2);
      expect(player().index, clips + 1);
    });

    test('lock-screen previous goes to the start of a dua', () async {
      await c.playAyah(1);
      await _settle();
      await finish(8);
      await lockScreen(-1);
      expect(c.index, 1);
      expect(player().index, 1, reason: 'the start of this dua');

      await c.playAyah(2);
      await _settle();
      await lockScreen(-1);
      expect(c.index, 1);
      expect(player().index, 1, reason: 'not its last clip');
    });

    test('the parts survive being saved and read back', () {
      final d = _dua('Sahih Muslim 2202');
      final back = Ayah.fromJson(d.toJson());
      expect(
        [for (final p in back.audioParts) (p.start, p.end)],
        [for (final p in d.audioParts) (p.start, p.end)],
      );
      expect(back.audioParts, hasLength(clips));
    });
  });

  testWidgets('the reader says a text-only dua is read along', (tester) async {
    JustAudioPlatform.instance = FakeJustAudio();
    final original = RecitationDownloads.instance;
    final tmp = Directory.systemTemp.createTempSync('dua_reader');
    RecitationDownloads.instance = RecitationDownloads(
      folder: () async => tmp,
    );
    addTearDown(() {
      RecitationDownloads.instance = original;
      tmp.deleteSync(recursive: true);
    });
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);

    final content = RecitationContent(
      id: 'reader_mixed',
      title: 'Mixed',
      ayahs: [_dua('Sahih Muslim 2202'), _dua('Sahih Muslim 2186')],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: FullAudioPlayerScreen(
          trackId: content.id,
          customContent: content,
          autoplay: false,
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
    }
    expect(find.text('Read along · no recording'), findsOneWidget);

    RecitationPlayback.instance.stop();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
    }
  });
}
