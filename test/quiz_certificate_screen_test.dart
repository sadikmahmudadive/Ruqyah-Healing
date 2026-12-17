import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/course_model.dart';
import 'package:ruqyahhealing/models/learn_lesson_model.dart';
import 'package:ruqyahhealing/screens/learn/learn_lesson_screen.dart';
import 'package:ruqyahhealing/screens/quiz_certificate_screen.dart';
import 'package:ruqyahhealing/services/course_access_service.dart';
import 'package:ruqyahhealing/services/learn_progress_service.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/fake_video_player.dart';

/// In-memory enrollments, so no test touches Firebase.
class _FakeStore implements CourseAccessStore {
  final Map<String, CourseEnrollment> data = {};
  final Map<String, StreamController<CourseEnrollment?>> _controllers = {};
  int saveCount = 0;

  /// When set, [save] waits for it, so a test can hold a save in flight.
  Completer<void>? gate;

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

  void emit(String courseId, String uid, CourseEnrollment? e) {
    _controllers[_key(courseId, uid)]?.add(e);
  }

  @override
  Future<void> save(String courseId, CourseEnrollment e) async {
    saveCount++;
    final g = gate;
    if (g != null) await g.future;
    final key = _key(courseId, e.userId);
    data[key] = e;
    _controllers[key]?.add(e);
  }
}

/// A store whose enrollment stream fails, then works after [heal].
class _BrokenStore implements CourseAccessStore {
  bool broken = true;

  @override
  Stream<CourseEnrollment?> watch(String courseId, String uid) => broken
      ? Stream<CourseEnrollment?>.error(StateError('offline'))
      : Stream<CourseEnrollment?>.value(
          CourseEnrollment(userId: uid, progressPercentage: 0, paid: true),
        );

  @override
  Future<void> save(String courseId, CourseEnrollment e) async {}
}

/// A store whose enrollment stream ends without a value.
class _SilentStore implements CourseAccessStore {
  @override
  Stream<CourseEnrollment?> watch(String courseId, String uid) =>
      const Stream<CourseEnrollment?>.empty();

  @override
  Future<void> save(String courseId, CourseEnrollment e) async {}
}

CourseModel _courseWith({
  required int questions,
  int lessons = 2,
  String id = 'c1',
}) {
  return CourseModel(
    courseId: id,
    title: 'Hijama safety basics',
    description: '',
    instructorId: 'i1',
    instructorName: 'Dr. Amina',
    priceBdt: 900,
    syllabus: [
      SyllabusModule(
        moduleId: 'm1',
        moduleTitle: 'Basics',
        lessons: [
          for (var i = 1; i <= lessons; i++)
            Lesson(
              lessonId: 'l$i',
              title: 'Lesson number $i',
              videoUrl: 'https://x/l$i.mp4',
            ),
        ],
      ),
    ],
    quizzes: questions == 0
        ? const []
        : [
            Quiz(
              quizId: 'q',
              title: 'Final quiz',
              questions: [
                for (var i = 1; i <= questions; i++)
                  QuizQuestion(
                    qId: 'q$i',
                    question: 'Question text $i?',
                    options: ['Q$i wrong', 'Q$i right'],
                    correctIndex: 1,
                  ),
              ],
            ),
          ],
  );
}

CourseEnrollment _enrolled({
  bool paid = true,
  List<String> completed = const ['l1', 'l2'],
  int? score,
}) => CourseEnrollment(
  userId: 'u1',
  progressPercentage: 0,
  completedLessons: completed,
  examScore: score,
  paid: paid,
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

Future<void> _settle(WidgetTester tester, [int steps = 6]) async {
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump(const Duration(milliseconds: 50));
}

/// Brings [f] on screen, scrolling the page if a lazy list has not built it.
Future<void> _reveal(WidgetTester tester, Finder f) async {
  if (f.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      f,
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }
  await tester.ensureVisible(f);
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await _reveal(tester, f);
  await tester.tap(f);
  await tester.pump(const Duration(milliseconds: 100));
}

/// Presses "Start quiz" when the quiz has not begun yet.
Future<void> _start(WidgetTester tester) async {
  if (find.textContaining('Question 1 of').evaluate().isNotEmpty) return;
  await _tap(tester, find.text('Start quiz'));
  await _settle(tester, 3);
}

/// Answers every question in order, choosing the right option for the
/// first [correct] and the wrong one for the rest, then submits.
Future<void> _answerAll(
  WidgetTester tester, {
  required int total,
  required int correct,
  bool submit = true,
}) async {
  await _start(tester);
  for (var i = 1; i <= total; i++) {
    await _reveal(tester, find.text('Question $i of $total'));
    expect(find.text('Question $i of $total'), findsOneWidget);
    await _tap(tester, find.text(i <= correct ? 'Q$i right' : 'Q$i wrong'));
    if (i < total) {
      await _tap(tester, find.text('Next question'));
      await _settle(tester, 2);
    }
  }
  if (submit) {
    await _tap(tester, find.text('Submit answers'));
    await _settle(tester, 6);
  }
}

final _certificateText = find.textContaining(
  RegExp('certificate', caseSensitive: false),
);

void main() {
  late _FakeStore store;
  late CourseAccessService access;

  setUp(() {
    store = _FakeStore();
    access = CourseAccessService(store: store, uid: () => 'u1');
  });

  Widget screen(CourseModel course, {CourseAccessService? a}) =>
      QuizCertificateScreen(course: course, access: a ?? access);

  testWidgets('answering at least 70% saves the score and shows the '
      'certificate', (tester) async {
    final course = _courseWith(questions: 10);
    store.data['c1/u1'] = _enrolled();
    await _pump(tester, screen(course));

    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    await _answerAll(tester, total: 10, correct: 7);

    expect(store.data['c1/u1']!.examScore, 70);
    expect(find.text('You passed'), findsOneWidget);
    expect(find.text('7 of 10 correct'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsOneWidget);
    expect(find.text('Hijama safety basics'), findsWidgets);
    final download = find.text('Download certificate');
    expect(download, findsOneWidget);

    await _tap(tester, download);
    await _settle(tester, 3);
    expect(find.text('Downloading certificate'), findsOneWidget);
    // Let the toast run out before the tree goes away.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await _dispose(tester);
  });

  testWidgets('69% shows a retry and no certificate', (tester) async {
    // 9 of 13 is 69.2%, which must not round up to a pass.
    final course = _courseWith(questions: 13);
    store.data['c1/u1'] = _enrolled();
    await _pump(tester, screen(course));

    await _answerAll(tester, total: 13, correct: 9);

    expect(find.text('69%'), findsWidgets);
    expect(find.text('Not passed yet'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    expect(find.text('Download certificate'), findsNothing);
    expect(store.data['c1/u1']!.examScore, isNull);
    // The locked state says how far off the pass mark the learner is.
    expect(
      find.text('Quiz not passed yet: best score 69%, needs 70%'),
      findsOneWidget,
    );

    await _tap(tester, find.text('Try the quiz again'));
    await _settle(tester, 3);
    expect(find.text('Question 1 of 13'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('lessons left shows the locked state naming them', (
    tester,
  ) async {
    final course = _courseWith(questions: 2, lessons: 3);
    store.data['c1/u1'] = _enrolled(completed: const ['l1']);
    await _pump(tester, screen(course));

    expect(find.text('Certificate locked'), findsOneWidget);
    expect(find.text('Lessons left to complete: 2'), findsOneWidget);
    expect(find.text('Lesson number 2'), findsOneWidget);
    expect(find.text('Lesson number 3'), findsOneWidget);
    expect(find.text('Lesson number 1'), findsNothing);
    expect(find.text('Quiz not passed yet: needs 70%'), findsOneWidget);

    // Passing the quiz saves the score but the certificate stays locked.
    await _answerAll(tester, total: 2, correct: 2);
    expect(store.data['c1/u1']!.examScore, 100);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    expect(find.text('Lessons left to complete: 2'), findsOneWidget);
    expect(find.textContaining('Quiz not passed'), findsNothing);
    await _dispose(tester);
  });

  testWidgets('an unpurchased course shows the locked state', (tester) async {
    final course = _courseWith(questions: 3);
    store.data['c1/u1'] = _enrolled(paid: false, score: 100);
    await _pump(tester, screen(course));

    expect(find.text('Certificate locked'), findsOneWidget);
    expect(find.text('Unlock this course first.'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    expect(find.text('Download certificate'), findsNothing);
    // No quiz for a course that is not owned.
    expect(find.textContaining('Question 1 of'), findsNothing);
    await _dispose(tester);

    // Not enrolled at all reads the same.
    store.data.clear();
    await _pump(tester, screen(course));
    expect(find.text('Unlock this course first.'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets("a course with no quiz questions shows 'no quiz available' and "
      'no certificate', (tester) async {
    // Even a paid, complete enrollment with a score cannot qualify.
    store.data['c1/u1'] = _enrolled(score: 100);
    await _pump(tester, screen(_courseWith(questions: 0)));
    expect(tester.takeException(), isNull);
    expect(
      find.text(
        'No quiz is available for this course yet, so no certificate '
        'can be earned.',
      ),
      findsOneWidget,
    );
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    expect(find.text('Download certificate'), findsNothing);
    await _dispose(tester);

    // A quiz whose question list is empty is the same as no quiz.
    final emptyQuiz = CourseModel(
      courseId: 'c1',
      title: 'Empty quiz',
      description: '',
      instructorId: 'i',
      priceBdt: 1,
      syllabus: _courseWith(questions: 0).syllabus,
      quizzes: const [Quiz(quizId: 'q', title: 'Q', questions: [])],
    );
    await _pump(tester, screen(emptyQuiz));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('No quiz is available'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    await _dispose(tester);

    // No lessons and no quiz: never eligible, never a crash.
    store.data['c0/u1'] = _enrolled(score: 100);
    await _pump(
      tester,
      screen(_courseWith(questions: 0, lessons: 0, id: 'c0')),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('This course has no lessons yet.'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    await _dispose(tester);

    // No lessons but a quiz: still locked, even after passing.
    store.data['c0/u1'] = _enrolled(score: 100);
    await _pump(
      tester,
      screen(_courseWith(questions: 1, lessons: 0, id: 'c0')),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('This course has no lessons yet.'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    await _dispose(tester);
  });

  testWidgets('an already eligible enrollment shows the certificate at once', (
    tester,
  ) async {
    store.data['c1/u1'] = _enrolled(score: 85);
    await _pump(tester, screen(_courseWith(questions: 2)));
    expect(find.text('Eligible for certificate'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsOneWidget);
    expect(find.text('Quiz score: 85%'), findsOneWidget);
    expect(find.textContaining('Question 1 of'), findsNothing);
    await _dispose(tester);
  });

  testWidgets('a double tap on Submit saves once', (tester) async {
    store.data['c1/u1'] = _enrolled();
    store.gate = Completer<void>();
    await _pump(tester, screen(_courseWith(questions: 1)));

    await _answerAll(tester, total: 1, correct: 1, submit: false);
    final submit = find.text('Submit answers');
    await tester.ensureVisible(submit);
    await tester.pump(const Duration(milliseconds: 50));
    // Two taps in the same frame: the second lands before any rebuild.
    await tester.tap(submit);
    await tester.tap(submit, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    if (submit.evaluate().isNotEmpty) {
      await tester.tap(submit, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }

    store.gate!.complete();
    await _settle(tester, 6);
    expect(store.saveCount, 2);
    expect(store.data['c1/u1']!.examScore, 100);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('a lower retake keeps the better saved score', (tester) async {
    // Lessons left, so the quiz stays on screen after the earlier pass.
    store.data['c1/u1'] = _enrolled(completed: const ['l1'], score: 90);
    await _pump(tester, screen(_courseWith(questions: 10)));

    await _answerAll(tester, total: 10, correct: 8);
    expect(store.data['c1/u1']!.examScore, 90);
    // Only the attempt was written.
    expect(store.saveCount, 1);
    expect(find.text('Your best score, 90%, is kept.'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('signed out: asks to sign in, offers no quiz, writes nothing', (
    tester,
  ) async {
    final signedOut = CourseAccessService(store: store, uid: () => null);
    await _pump(tester, screen(_courseWith(questions: 2), a: signedOut));
    expect(tester.takeException(), isNull);
    expect(
      find.text('Sign in to take the quiz and earn the certificate.'),
      findsOneWidget,
    );
    expect(find.textContaining('Question 1 of'), findsNothing);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    expect(store.saveCount, 0);
    await _dispose(tester);
  });

  testWidgets('a failing enrollment stream shows a retry, which recovers', (
    tester,
  ) async {
    final broken = _BrokenStore();
    final a = CourseAccessService(store: broken, uid: () => 'u1');
    await _pump(tester, screen(_courseWith(questions: 2), a: a));
    expect(tester.takeException(), isNull);
    expect(
      find.text(
        'We could not load your progress. Check your connection '
        'and try again.',
      ),
      findsOneWidget,
    );
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);

    broken.broken = false;
    await _tap(tester, find.text('Retry'));
    await _settle(tester, 4);
    expect(find.text('Start quiz'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('an enrollment stream that ends empty reads as not purchased', (
    tester,
  ) async {
    final a = CourseAccessService(store: _SilentStore(), uid: () => 'u1');
    await _pump(tester, screen(_courseWith(questions: 2), a: a));
    expect(tester.takeException(), isNull);
    expect(find.text('Unlock this course first.'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('leaving while a save is in flight, or after an emit, does not '
      'throw', (tester) async {
    store.data['c1/u1'] = _enrolled();
    store.gate = Completer<void>();
    await _pump(tester, screen(_courseWith(questions: 1)));
    await _answerAll(tester, total: 1, correct: 1);
    await _dispose(tester);

    store.gate!.complete();
    await tester.pump(const Duration(milliseconds: 100));
    store.emit('c1', 'u1', _enrolled(score: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a save that fails shows a toast and no certificate', (
    tester,
  ) async {
    // The store says paid, but the uid disappears before the save.
    String? uid = 'u1';
    final a = CourseAccessService(store: store, uid: () => uid);
    store.data['c1/u1'] = _enrolled();
    await _pump(tester, screen(_courseWith(questions: 1), a: a));
    await _answerAll(tester, total: 1, correct: 1, submit: false);
    uid = null;
    await _tap(tester, find.text('Submit answers'));
    await _settle(tester, 4);

    expect(tester.takeException(), isNull);
    expect(find.text('Score not saved'), findsOneWidget);
    expect(find.text('CERTIFICATE OF COMPLETION'), findsNothing);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await _dispose(tester);
  });

  testWidgets('with reduced motion the certificate is fully shown at once', (
    tester,
  ) async {
    store.data['c1/u1'] = _enrolled(score: 90);
    await _pump(
      tester,
      screen(_courseWith(questions: 1)),
      reduceMotion: true,
      settleSteps: 0,
    );
    await tester.pump();
    await tester.pump();
    final title = find.text('CERTIFICATE OF COMPLETION', skipOffstage: false);
    expect(title, findsOneWidget);
    for (final fade in tester.widgetList<FadeTransition>(
      find.ancestor(of: title, matching: find.byType(FadeTransition)),
    )) {
      expect(fade.opacity.value, 1.0);
    }
    await _dispose(tester);
  });

  testWidgets('no overflow at width 320 and text scale 2.0 (light, dark, '
      'RTL; quiz, result, locked and certificate)', (tester) async {
    for (final mode in ['light', 'dark', 'rtl']) {
      Future<void> pumpSmall(Widget w) => _pump(
        tester,
        w,
        width: 320,
        height: 640,
        textScale: 2.0,
        dark: mode != 'light',
        direction: mode == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
      );

      // Quiz in progress, then a failed result, with lessons left.
      store.data
        ..clear()
        ..['c1/u1'] = _enrolled(completed: const ['l1']);
      await pumpSmall(screen(_courseWith(questions: 2)));
      expect(tester.takeException(), isNull, reason: '$mode quiz');
      await _answerAll(tester, total: 2, correct: 0);
      expect(tester.takeException(), isNull, reason: '$mode result');
      await _dispose(tester);

      // Locked: not purchased.
      store.data.clear();
      await pumpSmall(screen(_courseWith(questions: 2)));
      expect(tester.takeException(), isNull, reason: '$mode locked');
      await _dispose(tester);

      // Certificate.
      store.data['c1/u1'] = _enrolled(score: 100);
      await pumpSmall(screen(_courseWith(questions: 2)));
      await _reveal(tester, find.text('Download certificate'));
      expect(tester.takeException(), isNull, reason: '$mode certificate');
      await _dispose(tester);
    }
  });

  group('two attempts', () {
    testWidgets('a passing score can be improved once, then no more', (
      tester,
    ) async {
      store.data['c1/u1'] = _enrolled();
      await _pump(tester, screen(_courseWith(questions: 10)));
      await _answerAll(tester, total: 10, correct: 7);
      expect(store.data['c1/u1']!.quizAttempts, 1);

      await _tap(tester, find.text('Improve your score'));
      await _settle(tester, 3);
      await _answerAll(tester, total: 10, correct: 9);

      expect(store.data['c1/u1']!.examScore, 90);
      expect(store.data['c1/u1']!.quizAttempts, 2);
      expect(find.text('Improve your score'), findsNothing);
      expect(find.text('Start quiz'), findsNothing);
      await _dispose(tester);
    });

    testWidgets('leaving midway uses the attempt', (tester) async {
      store.data['c1/u1'] = _enrolled();
      for (var i = 0; i < kQuizMaxAttempts; i++) {
        await _pump(tester, screen(_courseWith(questions: 2)));
        await _start(tester);
        await _dispose(tester);
      }
      await _pump(tester, screen(_courseWith(questions: 2)));
      expect(store.data['c1/u1']!.quizAttempts, 2);
      expect(find.text('Start quiz'), findsNothing);
      expect(
        find.text('You have used all your quiz attempts.'),
        findsOneWidget,
      );
      await _dispose(tester);
    });

    testWidgets('a certificate holder with an attempt left may improve', (
      tester,
    ) async {
      store.data['c1/u1'] = _enrolled(score: 80);
      await _pump(tester, screen(_courseWith(questions: 2)));
      expect(find.text('CERTIFICATE OF COMPLETION'), findsOneWidget);
      await _answerAll(tester, total: 2, correct: 2);
      expect(store.data['c1/u1']!.examScore, 100);
      expect(find.text('Quiz score: 100%'), findsOneWidget);
      await _dispose(tester);
    });
  });

  group('question timer', () {
    Future<void> wait(WidgetTester tester, int seconds) async {
      await tester.pump(Duration(seconds: seconds));
      await _settle(tester, 3);
    }

    testWidgets('no clock runs before Start quiz', (tester) async {
      store.data['c1/u1'] = _enrolled();
      await _pump(tester, screen(_courseWith(questions: 2)));
      await wait(tester, 120);
      expect(find.text('Start quiz'), findsOneWidget);
      expect(find.textContaining('Question 1 of'), findsNothing);
      expect(find.text('Not passed yet'), findsNothing);
      await _dispose(tester);
    });

    testWidgets('counts down and moves on when time runs out', (tester) async {
      store.data['c1/u1'] = _enrolled();
      await _pump(tester, screen(_courseWith(questions: 2)));
      await _start(tester);

      await wait(tester, 10);
      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('20s left'), findsOneWidget);
      await wait(tester, 20);
      expect(find.text('Question 2 of 2'), findsOneWidget);
      // The next question gets its own full time.
      expect(find.text('30s left'), findsOneWidget);
      await _dispose(tester);
    });

    testWidgets('the last question submits; unanswered counts as wrong and '
        'a retake gets a fresh clock', (tester) async {
      store.data['c1/u1'] = _enrolled();
      await _pump(tester, screen(_courseWith(questions: 2)));
      await _start(tester);

      // A selected option counts even if Next is never pressed.
      await _tap(tester, find.text('Q1 right'));
      await wait(tester, 30);
      await wait(tester, 30);
      expect(find.text('1 of 2 correct'), findsOneWidget);
      expect(find.text('Not passed yet'), findsOneWidget);
      expect(store.data['c1/u1']!.examScore, isNull);

      await wait(tester, 60);
      await _tap(tester, find.text('Try the quiz again'));
      await _settle(tester, 3);
      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(find.text('30s left'), findsOneWidget);
      await _dispose(tester);
    });

    testWidgets('Next restarts the clock, and reduced motion does not '
        'shorten it', (tester) async {
      store.data['c1/u1'] = _enrolled();
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _pump(tester, screen(_courseWith(questions: 2)));
      await _start(tester);
      await wait(tester, 10);
      expect(find.text('Question 1 of 2'), findsOneWidget);
      await _tap(tester, find.text('Q1 right'));
      await _tap(tester, find.text('Next question'));
      expect(find.text('30s left'), findsOneWidget);
      await _dispose(tester);
    });
  });

  group('Learn side guard', () {
    late VideoPlayerPlatform previousPlatform;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      previousPlatform = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = FakeVideoPlayer();
    });

    tearDown(() => VideoPlayerPlatform.instance = previousPlatform);

    testWidgets('no certificate text appears anywhere on a Learn lesson '
        'screen', (tester) async {
      const video = LearnLesson(
        id: 'v1',
        title: 'A free video',
        categoryId: 'quran',
        kind: LearnLessonKind.video,
        videoUrl: 'https://example.com/v1.mp4',
        durationMinutes: 5,
        order: 1,
      );
      const article = LearnLesson(
        id: 'a1',
        title: 'A free article',
        categoryId: 'quran',
        kind: LearnLessonKind.article,
        body: 'Read with care.',
        durationMinutes: 3,
        order: 2,
      );
      for (final lesson in [video, article]) {
        await _pump(
          tester,
          LearnLessonScreen(
            lesson: lesson,
            siblings: const [video, article],
            progress: LearnProgressService(),
          ),
        );
        expect(_certificateText, findsNothing, reason: lesson.id);
        expect(find.byType(QuizCertificateScreen), findsNothing);
        await _dispose(tester);
      }
    });

    test('no Learn (free) source file links to the quiz or certificate', () {
      final learnFiles = [
        'lib/screens/learn/learn_lesson_screen.dart',
        'lib/screens/learn/learn_free_view.dart',
        'lib/widgets/learn/lesson_card.dart',
        'lib/models/learn_lesson_model.dart',
      ];
      for (final path in learnFiles) {
        final source = File(path).readAsStringSync();
        expect(
          source.contains('quiz_certificate_screen'),
          isFalse,
          reason: path,
        );
        expect(source.contains('QuizCertificateScreen'), isFalse, reason: path);
      }
    });
  });
}
