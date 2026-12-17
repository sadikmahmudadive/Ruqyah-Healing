import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/course_model.dart';
import 'package:ruqyahhealing/models/learn_lesson_model.dart';
import 'package:ruqyahhealing/screens/learn/learn_lesson_screen.dart';
import 'package:ruqyahhealing/services/learn_progress_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ruqyahhealing/screens/course_detail_screen.dart';
import 'package:ruqyahhealing/screens/learn/course_player_screen.dart';
import 'package:ruqyahhealing/screens/quiz_certificate_screen.dart';
import 'package:ruqyahhealing/services/course_access_service.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:ruqyahhealing/widgets/learn/course_video_player.dart';
import 'package:ruqyahhealing/widgets/learn/unlock_card.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/fake_video_player.dart';

/// In-memory enrollments, so no test touches Firebase.
class _FakeStore implements CourseAccessStore {
  final Map<String, CourseEnrollment> data = {};
  final Map<String, StreamController<CourseEnrollment?>> _controllers = {};
  int saveCount = 0;

  String _key(String courseId, String uid) => '$courseId/$uid';

  @override
  Stream<CourseEnrollment?> watch(String courseId, String uid) async* {
    final key = _key(courseId, uid);
    yield data[key];
    final controller = _controllers.putIfAbsent(
      key,
      () => StreamController<CourseEnrollment?>.broadcast(),
    );
    yield* controller.stream;
  }

  /// Pushes [e] to every open watcher without going through [save].
  void emit(String courseId, String uid, CourseEnrollment? e) {
    _controllers[_key(courseId, uid)]?.add(e);
  }

  @override
  Future<void> save(String courseId, CourseEnrollment e) async {
    saveCount++;
    final key = _key(courseId, e.userId);
    data[key] = e;
    _controllers[key]?.add(e);
  }
}

const _course = CourseModel(
  courseId: 'c1',
  title: 'Tajweed from the start',
  description: 'Learn to recite with care, one rule at a time.',
  instructorId: 'i1',
  instructorName: 'Qari Abdul',
  isInstructorVerified: true,
  priceBdt: 1200,
  categoryId: 'quran',
  level: 'Beginner',
  rating: 4.8,
  reviewCount: 120,
  syllabus: [
    SyllabusModule(
      moduleId: 'm1',
      moduleTitle: 'Letters and sounds',
      lessons: [
        Lesson(
          lessonId: 'l1',
          title: 'Where each letter comes from',
          videoUrl: 'https://x/l1.mp4',
          durationSeconds: 480,
        ),
        Lesson(
          lessonId: 'l2',
          title: 'Heavy and light letters',
          videoUrl: 'https://x/l2.mp4',
          durationSeconds: 600,
        ),
      ],
    ),
  ],
  quizzes: [
    Quiz(
      quizId: 'qz1',
      title: 'Check',
      questions: [
        QuizQuestion(
          qId: 'q1',
          question: 'Which letter is heavy?',
          options: ['ص', 'س'],
          correctIndex: 0,
        ),
      ],
    ),
  ],
);

/// [_course] without any quiz questions.
const _noQuizCourse = CourseModel(
  courseId: 'c1',
  title: 'Tajweed from the start',
  description: 'Learn to recite with care, one rule at a time.',
  instructorId: 'i1',
  priceBdt: 1200,
  syllabus: [
    SyllabusModule(
      moduleId: 'm1',
      moduleTitle: 'Letters and sounds',
      lessons: [
        Lesson(
          lessonId: 'l1',
          title: 'Where each letter comes from',
          videoUrl: 'https://x/l1.mp4',
          durationSeconds: 480,
        ),
        Lesson(
          lessonId: 'l2',
          title: 'Heavy and light letters',
          videoUrl: 'https://x/l2.mp4',
          durationSeconds: 600,
        ),
      ],
    ),
  ],
  quizzes: [
    Quiz(
      quizId: 'qz0',
      title: 'Empty',
      questions: [
        QuizQuestion(
          qId: 'q0',
          question: 'No options yet',
          options: [],
          correctIndex: 0,
        ),
      ],
    ),
  ],
);

const _emptyCourse = CourseModel(
  courseId: 'c0',
  title: 'Coming soon',
  description: '',
  instructorId: 'i0',
  priceBdt: 900,
  syllabus: [],
  quizzes: [],
);

const _paid = CourseEnrollment(
  userId: 'u1',
  progressPercentage: 0,
  paid: true,
  paymentRef: 'mock',
);

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  double width = 400,
  double height = 900,
  double textScale = 1.0,
  TextDirection direction = TextDirection.ltr,
  bool dark = false,
  bool reduceMotion = false,
  int settleSteps = 6,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: reduceMotion,
        ),
        child: Directionality(textDirection: direction, child: c!),
      ),
      home: home,
    ),
  );
  await _settle(tester, settleSteps);
}

Future<void> _settle(WidgetTester tester, [int steps = 15]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump(const Duration(milliseconds: 50));
}

Finder _lessonRow(String title) => find.ancestor(
  of: find.text(title),
  matching: find.byKey(const ValueKey('course_lesson_row')),
);

void main() {
  late _FakeStore store;
  late CourseAccessService access;
  late FakeVideoPlayer fake;
  late VideoPlayerPlatform previousPlatform;

  setUp(() {
    store = _FakeStore();
    access = CourseAccessService(store: store, uid: () => 'u1');
    previousPlatform = VideoPlayerPlatform.instance;
    fake = FakeVideoPlayer();
    VideoPlayerPlatform.instance = fake;
  });

  tearDown(() => VideoPlayerPlatform.instance = previousPlatform);

  Widget detail(
    CourseModel course, {
    bool autoPreview = false,
    CourseAccessService? a,
  }) => CourseDetailScreen(
    course: course,
    autoPreview: autoPreview,
    access: a ?? access,
  );

  group('CourseDetailScreen', () {
    testWidgets('unowned: bottom bar says Unlock, lessons show a lock, '
        'preview is locked', (tester) async {
      await _pump(tester, detail(_course, autoPreview: true));

      expect(find.text('Unlock for Tk 1200'), findsOneWidget);
      expect(find.text('Continue'), findsNothing);
      expect(find.text('Where each letter comes from'), findsOneWidget);
      expect(find.text('Heavy and light letters'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(2));

      final player = tester.widget<CourseVideoPlayer>(
        find.byType(CourseVideoPlayer),
      );
      expect(player.locked, isTrue);
      expect(player.url, 'https://x/l1.mp4');

      // Locked lessons do nothing when tapped.
      await tester.tap(find.text('Heavy and light letters'));
      await _settle(tester);
      expect(find.byType(CoursePlayerScreen), findsNothing);

      await _dispose(tester);
    });

    testWidgets('owned: bottom bar says Continue, no lock, tapping a lesson '
        'opens the player', (tester) async {
      store.data['c1/u1'] = _paid;
      await _pump(tester, detail(_course));

      expect(find.text('Continue'), findsOneWidget);
      expect(find.textContaining('Unlock'), findsNothing);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

      await tester.ensureVisible(find.text('Heavy and light letters'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Heavy and light letters'));
      await _settle(tester);

      final player = tester.widget<CoursePlayerScreen>(
        find.byType(CoursePlayerScreen),
      );
      expect(player.lesson.lessonId, 'l2');
      expect(player.course.courseId, 'c1');
      final video = tester.widget<CourseVideoPlayer>(
        find.byType(CourseVideoPlayer),
      );
      expect(video.locked, isFalse);
      expect(video.url, 'https://x/l2.mp4');

      await _dispose(tester);
    });

    testWidgets('Continue opens the first unfinished lesson', (tester) async {
      store.data['c1/u1'] = const CourseEnrollment(
        userId: 'u1',
        progressPercentage: 50,
        completedLessons: ['l1'],
        paid: true,
      );
      await _pump(tester, detail(_course));

      await tester.tap(find.text('Continue'));
      await _settle(tester);

      expect(
        tester
            .widget<CoursePlayerScreen>(find.byType(CoursePlayerScreen))
            .lesson
            .lessonId,
        'l2',
      );
      await _dispose(tester);
    });

    testWidgets('Unlock opens the purchase sheet and, after paying, the bar '
        'changes to Continue', (tester) async {
      await _pump(tester, detail(_course));

      await tester.tap(find.text('Unlock for Tk 1200'));
      await _settle(tester, 6);
      expect(find.text('Pay Tk 1200'), findsOneWidget);

      await tester.tap(find.text('Pay Tk 1200'));
      await _settle(tester, 25);

      expect(store.data['c1/u1']?.paid, isTrue);
      expect(find.text('Pay Tk 1200'), findsNothing);
      expect(find.text('Unlock for Tk 1200'), findsNothing);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

      await _dispose(tester);
    });

    testWidgets('autoPreview starts the preview', (tester) async {
      await _pump(tester, detail(_course, autoPreview: true));
      expect(find.byType(CourseVideoPlayer), findsOneWidget);
      expect(fake.createdUrls, ['https://x/l1.mp4']);
      expect(fake.playCalls, 1);
      expect(fake.playing, isTrue);

      // Autoplay keeps the preview limit: it stops at 10s and shows the
      // Unlock card once.
      for (var i = 0; i < 13; i++) {
        fake.advance(const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 150));
      }
      await _settle(tester, 3);
      expect(fake.playing, isFalse);
      expect(fake.position, kPreviewLimit);
      expect(find.byType(UnlockCard), findsOneWidget);
      await _dispose(tester);

      // Without it the preview waits for a tap: nothing loads or plays.
      fake = FakeVideoPlayer();
      VideoPlayerPlatform.instance = fake;
      await _pump(tester, detail(_course));
      expect(find.byType(CourseVideoPlayer), findsNothing);
      expect(fake.createdUrls, isEmpty);
      expect(fake.playCalls, 0);
      expect(fake.playing, isFalse);

      // Tapping the poster asks for the preview, so it loads and plays.
      await tester.tap(find.text('Preview 10s'));
      await _settle(tester, 4);
      expect(find.byType(CourseVideoPlayer), findsOneWidget);
      expect(fake.createdUrls, ['https://x/l1.mp4']);
      expect(fake.playCalls, 1);
      await _dispose(tester);
    });

    testWidgets('a course with no lessons shows an empty curriculum message '
        'and no crash', (tester) async {
      await _pump(tester, detail(_emptyCourse, autoPreview: true));

      expect(tester.takeException(), isNull);
      expect(find.text('This course has no lessons yet.'), findsOneWidget);
      // The preview has nothing to play, so it says so inline.
      expect(find.text(CourseVideoPlayer.noVideoMessage), findsOneWidget);
      await _dispose(tester);

      store.data['c0/u1'] = _paid;
      await _pump(tester, detail(_emptyCourse));
      expect(tester.takeException(), isNull);
      expect(find.text('This course has no lessons yet.'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await _settle(tester);
      expect(find.byType(CoursePlayerScreen), findsNothing);
      await _dispose(tester);
    });

    testWidgets('Overview and Instructor tabs show the course details', (
      tester,
    ) async {
      await _pump(tester, detail(_course));

      await tester.tap(find.text('Overview'));
      await _settle(tester, 4);
      expect(
        find.text('Learn to recite with care, one rule at a time.'),
        findsOneWidget,
      );
      expect(find.text('Where each letter comes from'), findsNothing);

      await tester.tap(find.text('Instructor'));
      await _settle(tester, 4);
      expect(find.text('Qari Abdul'), findsWidgets);

      await _dispose(tester);
    });

    testWidgets('an enrollment emitted after dispose is ignored', (
      tester,
    ) async {
      await _pump(tester, detail(_course));
      await _dispose(tester);

      store.emit('c1', 'u1', _paid);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a signed-out user can browse the detail screen', (
      tester,
    ) async {
      final signedOut = CourseAccessService(store: store, uid: () => null);
      await _pump(tester, detail(_course, a: signedOut));
      expect(tester.takeException(), isNull);
      expect(find.text('Unlock for Tk 1200'), findsOneWidget);
      await _dispose(tester);
    });

    testWidgets('no overflow at width 320 and text scale 2.0 (light, dark, '
        'RTL; owned and not)', (tester) async {
      for (final owned in [false, true]) {
        for (final mode in ['light', 'dark', 'rtl']) {
          store.data.clear();
          if (owned) store.data['c1/u1'] = _paid;
          await _pump(
            tester,
            detail(_course, autoPreview: !owned),
            width: 320,
            height: 640,
            textScale: 2.0,
            dark: mode != 'light',
            direction: mode == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
          );
          final reason = 'owned=$owned $mode';
          expect(tester.takeException(), isNull, reason: reason);
          for (final tab in ['Overview', 'Instructor', 'Curriculum']) {
            // Below the fold on a small phone with big text.
            await tester.ensureVisible(find.text(tab, skipOffstage: false));
            await tester.pump(const Duration(milliseconds: 100));
            await tester.tap(find.text(tab));
            await _settle(tester, 4);
            expect(tester.takeException(), isNull, reason: '$reason $tab');
          }
          expect(
            find.text(owned ? 'Continue' : 'Unlock for Tk 1200'),
            findsOneWidget,
          );
          await _dispose(tester);
        }
      }
      await _pump(
        tester,
        detail(_emptyCourse),
        width: 320,
        height: 640,
        textScale: 2.0,
      );
      expect(tester.takeException(), isNull);
      await _dispose(tester);
    });
  });

  group('full screen video', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('survives the phone turning to landscape on every screen', (
      tester,
    ) async {
      store.data['c1/u1'] = _paid;
      const lesson = LearnLesson(
        id: 'v1',
        title: 'A free video',
        categoryId: 'quran',
        kind: LearnLessonKind.video,
        videoUrl: 'https://example.com/v1.mp4',
        durationMinutes: 5,
        order: 1,
      );
      final screens = <Widget>[
        CoursePlayerScreen(
          course: _course,
          lesson: _course.allLessons.first,
          access: access,
        ),
        detail(_course, autoPreview: true),
        LearnLessonScreen(
          lesson: lesson,
          siblings: const [lesson],
          progress: LearnProgressService(),
        ),
      ];
      for (final screen in screens) {
        final reason = '${screen.runtimeType}';
        // Only someone who has not bought the course sees the preview.
        if (screen is CourseDetailScreen) store.data.clear();
        await _pump(tester, screen, width: 400, height: 900);
        await tester.tap(find.byTooltip('Full screen'));
        await _settle(tester, 3);

        tester.view.physicalSize = const Size(900, 400);
        await _settle(tester, 4);
        expect(tester.takeException(), isNull, reason: reason);
        expect(
          tester.getSize(find.byKey(const ValueKey('video_surface'))),
          const Size(900, 400),
          reason: reason,
        );

        // Controls hide while a video plays; a tap brings them back.
        final shown = tester.widget<AnimatedOpacity>(
          find.ancestor(
            of: find.byTooltip('Exit full screen'),
            matching: find.byType(AnimatedOpacity),
          ),
        );
        if (shown.opacity == 0) {
          await tester.tapAt(const Offset(100, 100));
          await _settle(tester, 4);
        }
        await tester.tap(find.byTooltip('Exit full screen'));
        tester.view.physicalSize = const Size(400, 900);
        await _settle(tester, 4);
        expect(tester.takeException(), isNull, reason: reason);
        expect(find.byTooltip('Full screen'), findsOneWidget, reason: reason);
        await _dispose(tester);
      }
    });
  });

  group('CoursePlayerScreen', () {
    Widget playerFor(Lesson lesson, {CourseModel course = _course}) =>
        CoursePlayerScreen(course: course, lesson: lesson, access: access);

    final l1 = _course.allLessons[0];
    final l2 = _course.allLessons[1];

    testWidgets("finishing the last lesson shows 'Take the quiz'", (
      tester,
    ) async {
      store.data['c1/u1'] = const CourseEnrollment(
        userId: 'u1',
        progressPercentage: 50,
        completedLessons: ['l1'],
        paid: true,
      );
      await _pump(tester, playerFor(l2));
      expect(find.text('Take the quiz'), findsNothing);
      expect(find.text('Heavy and light letters'), findsWidgets);

      tester
          .widget<CourseVideoPlayer>(find.byType(CourseVideoPlayer))
          .onEnded!();
      await _settle(tester, 4);

      expect(store.data['c1/u1']!.completedLessons, ['l1', 'l2']);
      await tester.ensureVisible(find.text('Take the quiz'));
      expect(find.text('Take the quiz'), findsOneWidget);

      await _dispose(tester);
    });

    testWidgets('a passed quiz offers the certificate instead', (tester) async {
      store.data['c1/u1'] = const CourseEnrollment(
        userId: 'u1',
        progressPercentage: 100,
        completedLessons: ['l1', 'l2'],
        examScore: 100,
        paid: true,
      );
      await _pump(tester, playerFor(l2));

      final download = find.text('Download certificate');
      await tester.ensureVisible(download);
      expect(download, findsOneWidget);
      expect(find.text('Take the quiz', skipOffstage: false), findsNothing);

      await tester.tap(download);
      await _settle(tester, 6);
      expect(find.byType(QuizCertificateScreen), findsOneWidget);

      await _dispose(tester);
    });

    testWidgets('all lessons done but no quiz questions: no quiz card', (
      tester,
    ) async {
      store.data['c1/u1'] = const CourseEnrollment(
        userId: 'u1',
        progressPercentage: 100,
        completedLessons: ['l1', 'l2'],
        paid: true,
      );
      await _pump(tester, playerFor(l2, course: _noQuizCourse));
      // The enrollment arrived (the lesson reads as done)...
      expect(find.text('Completed', skipOffstage: false), findsWidgets);
      expect(find.text('Take the quiz', skipOffstage: false), findsNothing);

      await _dispose(tester);
    });

    testWidgets('with reduced motion the quiz card is fully shown at once', (
      tester,
    ) async {
      store.data['c1/u1'] = const CourseEnrollment(
        userId: 'u1',
        progressPercentage: 100,
        completedLessons: ['l1', 'l2'],
        paid: true,
      );
      await _pump(tester, playerFor(l2), reduceMotion: true, settleSteps: 0);
      // Let the enrollment arrive, then look at the very next frame.
      await tester.pump();
      await tester.pump();

      final quiz = find.text('Take the quiz', skipOffstage: false);
      expect(quiz, findsOneWidget);
      final fade = tester.widget<FadeTransition>(
        find.ancestor(of: quiz, matching: find.byType(FadeTransition)).first,
      );
      expect(fade.opacity.value, 1.0);

      await _dispose(tester);
    });

    testWidgets('a lesson completes once even if the end fires twice', (
      tester,
    ) async {
      store.data['c1/u1'] = _paid;
      await _pump(tester, playerFor(l1));

      final onEnded = tester
          .widget<CourseVideoPlayer>(find.byType(CourseVideoPlayer))
          .onEnded!;
      onEnded();
      onEnded();
      await _settle(tester, 4);
      onEnded();
      await _settle(tester, 4);

      expect(store.saveCount, 1);
      expect(store.data['c1/u1']!.completedLessons, ['l1']);
      // One of two lessons: no quiz yet.
      expect(find.text('Take the quiz'), findsNothing);

      await _dispose(tester);
    });

    testWidgets('leaving while the save is in flight does not throw', (
      tester,
    ) async {
      store.data['c1/u1'] = _paid;
      await _pump(tester, playerFor(l1));
      tester
          .widget<CourseVideoPlayer>(find.byType(CourseVideoPlayer))
          .onEnded!();
      await _dispose(tester);
      store.emit('c1', 'u1', _paid);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
    });

    testWidgets('picking another lesson plays it', (tester) async {
      store.data['c1/u1'] = _paid;
      await _pump(tester, playerFor(l1));

      final row = _lessonRow('Heavy and light letters');
      await tester.ensureVisible(row);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(row);
      await _settle(tester, 4);

      expect(
        tester.widget<CourseVideoPlayer>(find.byType(CourseVideoPlayer)).url,
        'https://x/l2.mp4',
      );
      await _dispose(tester);
    });

    testWidgets('a lesson with an empty video url shows an inline message', (
      tester,
    ) async {
      const course = CourseModel(
        courseId: 'c3',
        title: 'Missing video',
        description: '',
        instructorId: 'i',
        priceBdt: 100,
        syllabus: [
          SyllabusModule(
            moduleId: 'm',
            moduleTitle: 'M',
            lessons: [Lesson(lessonId: 'x', title: 'No video', videoUrl: '')],
          ),
        ],
        quizzes: [],
      );
      store.data['c3/u1'] = _paid;
      await _pump(tester, playerFor(course.allLessons.first, course: course));

      expect(tester.takeException(), isNull);
      expect(find.text(CourseVideoPlayer.noVideoMessage), findsOneWidget);
      await _dispose(tester);
    });

    testWidgets('a lesson with no video can be marked complete by hand, '
        'which opens the way to the quiz', (tester) async {
      const course = CourseModel(
        courseId: 'c3',
        title: 'Missing video',
        description: '',
        instructorId: 'i',
        priceBdt: 100,
        syllabus: [
          SyllabusModule(
            moduleId: 'm',
            moduleTitle: 'M',
            lessons: [Lesson(lessonId: 'x', title: 'No video', videoUrl: '')],
          ),
        ],
        quizzes: [
          Quiz(
            quizId: 'q',
            title: 'Q',
            questions: [
              QuizQuestion(
                qId: 'q1',
                question: 'One?',
                options: ['a', 'b'],
                correctIndex: 0,
              ),
            ],
          ),
        ],
      );
      store.data['c3/u1'] = _paid;
      await _pump(tester, playerFor(course.allLessons.first, course: course));

      final mark = find.text('Mark as complete');
      expect(mark, findsOneWidget);
      expect(find.text('Take the quiz'), findsNothing);
      await tester.tap(mark);
      await tester.tap(mark, warnIfMissed: false);
      await _settle(tester, 4);

      expect(store.saveCount, 1);
      expect(store.data['c3/u1']!.completedLessons, ['x']);
      expect(find.text('Mark as complete'), findsNothing);
      final quiz = find.text('Take the quiz');
      await tester.ensureVisible(quiz);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(quiz);
      await _settle(tester, 8);

      final opened = tester.widget<QuizCertificateScreen>(
        find.byType(QuizCertificateScreen),
      );
      expect(opened.course.courseId, 'c3');
      expect(opened.access, same(access));
      await _dispose(tester);
    });

    testWidgets('a lesson with a video has no manual complete button', (
      tester,
    ) async {
      store.data['c1/u1'] = _paid;
      await _pump(tester, playerFor(l1));
      expect(find.text('Mark as complete'), findsNothing);
      await _dispose(tester);
    });

    testWidgets('no overflow at width 320 and text scale 2.0 (light, dark, '
        'RTL)', (tester) async {
      store.data['c1/u1'] = const CourseEnrollment(
        userId: 'u1',
        progressPercentage: 100,
        completedLessons: ['l1', 'l2'],
        paid: true,
      );
      for (final mode in ['light', 'dark', 'rtl']) {
        await _pump(
          tester,
          playerFor(l2),
          width: 320,
          height: 640,
          textScale: 2.0,
          dark: mode != 'light',
          direction: mode == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(tester.takeException(), isNull, reason: mode);
        await tester.ensureVisible(find.text('Take the quiz'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: mode);
        await _dispose(tester);
      }
    });
  });
}
