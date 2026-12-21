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
        ayahs: [_dua('Sunan Abi Dawood 5088'), jibril],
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
        'https://www.hisnmuslim.com/audio/ar/86.mp3',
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
            ayahs: [evilEye, _dua('Sunan Abi Dawood 5088')],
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
        'Sahih Muslim 2202': 4400,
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
      final plain = _dua('Sunan Abi Dawood 5088');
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
      expect(children, hasLength(content.ayahs.length));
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
