import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/course_model.dart';
import 'package:ruqyahhealing/models/learn_lesson_model.dart';
import 'package:ruqyahhealing/screens/learn/courses_view.dart';
import 'package:ruqyahhealing/screens/learn/learn_free_view.dart';
import 'package:ruqyahhealing/screens/signin_screen.dart';
import 'package:ruqyahhealing/screens/tabs/learn_tab.dart';
import 'package:ruqyahhealing/screens/tabs/services_tab.dart';
import 'package:ruqyahhealing/services/course_access_service.dart';
import 'package:ruqyahhealing/services/learn_content_source.dart';
import 'package:ruqyahhealing/services/learn_progress_service.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:ruqyahhealing/widgets/learn/category_row.dart';
import 'package:ruqyahhealing/widgets/learn/course_card.dart';
import 'package:ruqyahhealing/widgets/learn/learn_switch.dart';
import 'package:ruqyahhealing/widgets/learn/lesson_card.dart';
import 'package:ruqyahhealing/widgets/learn/purchase_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/fake_video_player.dart';

/// In-memory enrollments, so no test touches Firebase. [failSaves] makes
/// every write throw, like a dropped connection.
class _FakeStore implements CourseAccessStore {
  final Map<String, CourseEnrollment> data = {};
  final Map<String, StreamController<CourseEnrollment?>> _controllers = {};
  int saveCount = 0;
  bool failSaves = false;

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

  @override
  Future<void> save(String courseId, CourseEnrollment e) async {
    if (failSaves) throw Exception('offline');
    saveCount++;
    final key = _key(courseId, e.userId);
    data[key] = e;
    _controllers[key]?.add(e);
  }
}

const _quranLesson = LearnLesson(
  id: 'q1',
  title: 'Starting with the letters',
  categoryId: 'quran',
  kind: LearnLessonKind.article,
  body: 'Alif, ba, ta.',
  durationMinutes: 4,
  order: 1,
);

const _hadisLesson = LearnLesson(
  id: 'h1',
  title: 'Reading a hadith well',
  categoryId: 'hadis',
  kind: LearnLessonKind.article,
  body: 'A chain and a text.',
  durationMinutes: 4,
  order: 1,
);

const _course = CourseModel(
  courseId: 'c1',
  title: 'Tajweed from the start',
  description: 'Learn to recite with care.',
  instructorId: 'i1',
  instructorName: 'Qari Abdul',
  priceBdt: 1200,
  categoryId: 'quran',
  level: 'Beginner',
  syllabus: [
    SyllabusModule(
      moduleId: 'm1',
      moduleTitle: 'Module',
      lessons: [
        Lesson(lessonId: 'l1', title: 'L1', videoUrl: 'https://x/v.mp4'),
      ],
    ),
  ],
  quizzes: [],
);

const _hadisCourse = CourseModel(
  courseId: 'c2',
  title: 'Hadith in depth',
  description: 'Chains and texts.',
  instructorId: 'i2',
  priceBdt: 1500,
  categoryId: 'hadis',
  syllabus: [],
  quizzes: [],
);

Future<void> _pumpApp(
  WidgetTester tester,
  Widget home, {
  double width = 400,
  double height = 900,
  double textScale = 1.0,
  TextDirection direction = TextDirection.ltr,
  bool dark = false,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: direction, child: c!),
      ),
      home: home,
    ),
  );
  await _settle(tester, 6);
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

Finder _switchOption(String label) =>
    find.descendant(of: find.byType(LearnSwitch), matching: find.text(label));

Finder _chip(String title) =>
    find.descendant(of: find.byType(CategoryRow), matching: find.text(title));

void main() {
  late _FakeStore store;
  late CourseAccessService access;
  late LearnProgressService progress;
  late LearnContentSource previousSource;
  late VideoPlayerPlatform previousPlatform;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = _FakeStore();
    access = CourseAccessService(store: store, uid: () => 'u1');
    progress = LearnProgressService();
    previousSource = LearnContentSource.instance;
    LearnContentSource.instance = LearnContentSource(
      courses: () => Stream.value(const [_course, _hadisCourse]),
      lessons: () => Stream.value(const [_quranLesson, _hadisLesson]),
    );
    previousPlatform = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = FakeVideoPlayer();
  });

  tearDown(() {
    LearnContentSource.instance = previousSource;
    VideoPlayerPlatform.instance = previousPlatform;
  });

  LearnTab tab({LearnSide side = LearnSide.learn, CourseAccessService? a}) =>
      LearnTab(initialSide: side, access: a ?? access, progress: progress);

  testWidgets('opens on Learn by default and on Courses with initialSide', (
    tester,
  ) async {
    expect(const LearnTab().initialSide, LearnSide.learn);

    await _pumpApp(tester, tab());
    expect(find.byType(LearnFreeView), findsOneWidget);
    expect(find.byType(CoursesView), findsNothing);
    expect(
      tester.widget<LearnSwitch>(find.byType(LearnSwitch)).side,
      LearnSide.learn,
    );
    await _dispose(tester);

    await _pumpApp(tester, tab(side: LearnSide.courses));
    expect(find.byType(CoursesView), findsOneWidget);
    expect(find.byType(LearnFreeView), findsNothing);
    expect(
      tester.widget<LearnSwitch>(find.byType(LearnSwitch)).side,
      LearnSide.courses,
    );
    await _dispose(tester);
  });

  testWidgets('switching sides keeps the selected category', (tester) async {
    await _pumpApp(tester, tab());

    await tester.ensureVisible(_chip('Hadis Sikkha'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(_chip('Hadis Sikkha'));
    await _settle(tester);
    expect(
      tester.widget<LearnFreeView>(find.byType(LearnFreeView)).categoryId,
      'hadis',
    );
    expect(find.text('Reading a hadith well'), findsOneWidget);
    expect(find.text('Starting with the letters'), findsNothing);

    await tester.tap(_switchOption('Courses'));
    await _settle(tester);

    expect(find.byType(CoursesView), findsOneWidget);
    expect(
      tester.widget<CoursesView>(find.byType(CoursesView)).categoryId,
      'hadis',
    );
    expect(
      tester.widget<CategoryRow>(find.byType(CategoryRow)).selectedId,
      'hadis',
    );
    expect(find.text('Hadith in depth'), findsOneWidget);
    expect(find.text('Tajweed from the start'), findsNothing);

    await tester.tap(_switchOption('Learn'));
    await _settle(tester);
    expect(
      tester.widget<LearnFreeView>(find.byType(LearnFreeView)).categoryId,
      'hadis',
    );

    await _dispose(tester);
  });

  testWidgets('category counts follow the active side', (tester) async {
    await _pumpApp(tester, tab());
    expect(find.text('1 Lessons'), findsNWidgets(2));

    await tester.tap(_switchOption('Courses'));
    await _settle(tester);
    expect(find.text('1 Courses'), findsNWidgets(2));
    expect(find.textContaining('Lessons'), findsNothing);

    await _dispose(tester);
  });

  testWidgets("Learn side shows no 'Tk' or 'Certificate'", (tester) async {
    await _pumpApp(tester, tab());

    expect(find.byType(LessonCard), findsWidgets);
    expect(find.textContaining('Tk'), findsNothing);
    expect(find.textContaining('Certificate'), findsNothing);
    expect(find.textContaining('Preview'), findsNothing);
    expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);

    await _dispose(tester);
  });

  testWidgets('Courses side shows both', (tester) async {
    await _pumpApp(tester, tab(side: LearnSide.courses));

    expect(find.byType(CourseCard), findsWidgets);
    expect(find.textContaining('Tk'), findsWidgets);
    expect(find.textContaining('Certificate'), findsWidgets);

    await _dispose(tester);
  });

  testWidgets('purchase sheet: Pay unlocks the course (fake store)', (
    tester,
  ) async {
    await _pumpApp(tester, tab(side: LearnSide.courses));
    expect(find.text('Owned'), findsNothing);

    final result = showPurchaseSheet(
      tester.element(find.byType(CoursesView)),
      _course,
      access: access,
    );
    await _settle(tester, 6);

    expect(find.text('Test payment'), findsOneWidget);
    expect(find.text('Tajweed from the start'), findsWidgets);
    expect(find.text('Pay Tk 1200'), findsOneWidget);

    await tester.tap(find.text('Pay Tk 1200'));
    await _settle(tester, 25);

    expect(await result, isTrue);
    final saved = store.data['c1/u1'];
    expect(saved, isNotNull);
    expect(saved!.paid, isTrue);
    expect(saved.paymentRef, 'mock');
    expect(find.text('Pay Tk 1200'), findsNothing);
    expect(find.text('Owned'), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('purchase sheet signed out: no enrollment written and sign-in '
      'is opened', (tester) async {
    final signedOut = CourseAccessService(store: store, uid: () => null);
    await _pumpApp(tester, tab(side: LearnSide.courses, a: signedOut));

    final result = showPurchaseSheet(
      tester.element(find.byType(CoursesView)),
      _course,
      access: signedOut,
    );
    await _settle(tester, 6);
    await tester.tap(find.text('Pay Tk 1200'));
    await _settle(tester, 15);

    expect(await result, isFalse);
    expect(store.saveCount, 0);
    expect(store.data, isEmpty);
    expect(find.byType(SignInScreen), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('purchase failure shows Retry and the course stays locked', (
    tester,
  ) async {
    store.failSaves = true;
    await _pumpApp(tester, tab(side: LearnSide.courses));

    final result = showPurchaseSheet(
      tester.element(find.byType(CoursesView)),
      _course,
      access: access,
    );
    await _settle(tester, 6);
    await tester.tap(find.text('Pay Tk 1200'));
    await _settle(tester, 15);

    expect(await result, isFalse);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Owned'), findsNothing);
    expect(store.data, isEmpty);

    // Retry opens the sheet again.
    await tester.tap(find.text('Retry'));
    await _settle(tester, 6);
    expect(find.text('Pay Tk 1200'), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets("Services 'Courses' card opens the tab on the Courses side", (
    tester,
  ) async {
    await _pumpApp(tester, const ServicesTab(), height: 900);
    await tester.pump(const Duration(seconds: 2));

    final card = find.text('COURSES');
    await tester.scrollUntilVisible(
      card,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(card);
    await _settle(tester, 10);

    final learnTab = tester.widget<LearnTab>(find.byType(LearnTab));
    expect(learnTab.initialSide, LearnSide.courses);
    expect(find.byType(CoursesView), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('the shell has no overflow at width 320 and text scale 2.0', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'learn_last': 'q1'});
    for (final side in LearnSide.values) {
      await _pumpApp(
        tester,
        tab(side: side),
        width: 320,
        height: 640,
        textScale: 2.0,
      );
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: '$side');
      // The active list is still reached on a small phone with big text.
      expect(
        find.byType(side == LearnSide.learn ? LearnFreeView : CoursesView),
        findsOneWidget,
      );
      await _dispose(tester);
    }
  });

  testWidgets('the purchase sheet has no overflow at 320 and 2.0x', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      tab(side: LearnSide.courses),
      width: 320,
      height: 640,
      textScale: 2.0,
    );
    unawaited(
      showPurchaseSheet(
        tester.element(find.byType(LearnSwitch)),
        _course,
        access: access,
      ),
    );
    await _settle(tester, 6);

    expect(tester.takeException(), isNull);
    expect(find.text('Pay Tk 1200'), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('both sides lay out right-to-left in dark mode', (tester) async {
    for (final side in LearnSide.values) {
      await _pumpApp(
        tester,
        tab(side: side),
        direction: TextDirection.rtl,
        dark: true,
        width: 390,
      );
      await _settle(tester);
      expect(tester.takeException(), isNull, reason: '$side');
      expect(find.byType(LearnSwitch), findsOneWidget);
      await _dispose(tester);
    }
  });
}
