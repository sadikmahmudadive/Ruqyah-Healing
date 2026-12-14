import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/course_model.dart';
import 'package:ruqyahhealing/screens/course_detail_screen.dart';
import 'package:ruqyahhealing/screens/learn/courses_view.dart';
import 'package:ruqyahhealing/services/course_access_service.dart';
import 'package:ruqyahhealing/services/learn_content_source.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:ruqyahhealing/widgets/animations/shimmer.dart';
import 'package:ruqyahhealing/widgets/empty_state.dart';
import 'package:ruqyahhealing/widgets/learn/course_card.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/fake_video_player.dart';

/// In-memory enrollments, so no test touches Firebase.
class _FakeStore implements CourseAccessStore {
  final Map<String, CourseEnrollment> data = {};
  final Map<String, StreamController<CourseEnrollment?>> _controllers = {};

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
    final key = _key(courseId, e.userId);
    data[key] = e;
    _controllers[key]?.add(e);
  }
}

CourseModel _course(String id, String category, String title, double price) {
  return CourseModel(
    courseId: id,
    title: title,
    description: 'About $title',
    instructorId: 'i_$id',
    instructorName: 'Teacher $id',
    priceBdt: price,
    categoryId: category,
    level: 'Beginner',
    rating: 4.5,
    reviewCount: 10,
    syllabus: const [
      SyllabusModule(
        moduleId: 'm1',
        moduleTitle: 'Module',
        lessons: [
          Lesson(lessonId: 'l1', title: 'L1', videoUrl: 'https://x/v.mp4'),
        ],
      ),
    ],
    quizzes: const [],
  );
}

final _quran = _course('c1', 'quran', 'Tajweed from the start', 1200);
final _hadis = _course('c2', 'hadis', 'Reading hadith well', 1500);
final _all = [_quran, _hadis];

Future<void> _pumpView(
  WidgetTester tester,
  CourseAccessService access, {
  String? categoryId,
  void Function(Map<String, int>)? onCounts,
  double width = 400,
  double height = 1000,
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
      home: Scaffold(
        body: CoursesView(
          categoryId: categoryId,
          onCounts: onCounts ?? (_) {},
          access: access,
        ),
      ),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  late _FakeStore store;
  late CourseAccessService access;
  late LearnContentSource previousSource;
  late VideoPlayerPlatform previousPlatform;

  setUp(() {
    store = _FakeStore();
    access = CourseAccessService(store: store, uid: () => 'u1');
    previousSource = LearnContentSource.instance;
    LearnContentSource.instance = LearnContentSource(
      courses: () => Stream.value(_all),
    );
    previousPlatform = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = FakeVideoPlayer();
  });

  tearDown(() {
    LearnContentSource.instance = previousSource;
    VideoPlayerPlatform.instance = previousPlatform;
  });

  testWidgets('lists courses with price, Certificate badge and Preview', (
    tester,
  ) async {
    await _pumpView(tester, access);

    expect(find.byType(CourseCard), findsNWidgets(2));
    expect(find.text('Tajweed from the start'), findsOneWidget);
    expect(find.text('Reading hadith well'), findsOneWidget);
    expect(find.text('Tk 1200'), findsOneWidget);
    expect(find.text('Tk 1500'), findsOneWidget);
    expect(find.text('Certificate'), findsNWidgets(2));
    expect(find.text('Preview 10s'), findsNWidgets(2));
    expect(find.text('Owned'), findsNothing);
    expect(find.text('My courses'), findsNothing);

    await _dispose(tester);
  });

  testWidgets('owned courses show Owned, not Preview, and appear in My '
      'courses', (tester) async {
    store.data['c2/u1'] = const CourseEnrollment(
      userId: 'u1',
      progressPercentage: 50,
      paid: true,
      paymentRef: 'mock',
    );
    await _pumpView(tester, access);

    expect(find.text('Owned'), findsOneWidget);
    expect(find.text('Preview 10s'), findsOneWidget);
    expect(find.text('My courses'), findsOneWidget);
    // Once in the strip and once as a card.
    expect(find.text('Reading hadith well'), findsNWidgets(2));
    expect(find.text('50%'), findsOneWidget);

    await _dispose(tester);
  });

  testWidgets('an unpaid enrollment is not owned', (tester) async {
    store.data['c2/u1'] = const CourseEnrollment(
      userId: 'u1',
      progressPercentage: 0,
    );
    await _pumpView(tester, access);

    expect(find.text('Owned'), findsNothing);
    expect(find.text('My courses'), findsNothing);

    await _dispose(tester);
  });

  testWidgets('category filter works and an empty category shows the empty '
      'state', (tester) async {
    await _pumpView(tester, access, categoryId: 'quran');
    expect(find.byType(CourseCard), findsOneWidget);
    expect(find.text('Tajweed from the start'), findsOneWidget);
    expect(find.text('Reading hadith well'), findsNothing);
    await _dispose(tester);

    await _pumpView(tester, access, categoryId: 'sirat');
    expect(find.byType(CourseCard), findsNothing);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('No courses here yet'), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('onCounts reports courses per category over all courses', (
    tester,
  ) async {
    final reports = <Map<String, int>>[];
    await _pumpView(tester, access, categoryId: 'hadis', onCounts: reports.add);

    expect(reports, isNotEmpty);
    expect(reports.last, {'quran': 1, 'hadis': 1});

    await _dispose(tester);
  });

  testWidgets('shows shimmer placeholders while loading', (tester) async {
    final never = StreamController<List<CourseModel>>();
    addTearDown(never.close);
    LearnContentSource.instance = LearnContentSource(
      courses: () => never.stream,
    );
    await _pumpView(tester, access);

    expect(find.byType(ShimmerBox), findsWidgets);
    expect(find.byType(CourseCard), findsNothing);

    await _dispose(tester);
  });

  testWidgets('Preview opens the course detail with autoPreview', (
    tester,
  ) async {
    await _pumpView(tester, access, categoryId: 'quran');

    await tester.tap(find.text('Preview 10s'));
    await _settle(tester);

    expect(tester.takeException(), isNull);
    final detail = tester.widget<CourseDetailScreen>(
      find.byType(CourseDetailScreen),
    );
    expect(detail.course.courseId, 'c1');
    expect(detail.autoPreview, isTrue);

    await _dispose(tester);
  });

  testWidgets('tapping a card opens the course detail without autoPreview', (
    tester,
  ) async {
    await _pumpView(tester, access, categoryId: 'quran');

    await tester.tap(find.text('Tajweed from the start'));
    await _settle(tester);

    expect(tester.takeException(), isNull);
    final detail = tester.widget<CourseDetailScreen>(
      find.byType(CourseDetailScreen),
    );
    expect(detail.course.courseId, 'c1');
    expect(detail.autoPreview, isFalse);
    // The injected access service reaches the detail screen.
    expect(detail.access, same(access));

    await _dispose(tester);
  });

  testWidgets('an owned course opens a detail screen that knows it is owned', (
    tester,
  ) async {
    store.data['c1/u1'] = const CourseEnrollment(
      userId: 'u1',
      progressPercentage: 0,
      paid: true,
    );
    await _pumpView(tester, access, categoryId: 'quran');

    // Owned courses also sit in the My courses strip; open the card.
    await tester.tap(find.byType(CourseCard));
    await _settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.textContaining('Unlock'), findsNothing);

    await _dispose(tester);
  });

  testWidgets('no overflow at width 320 and text scale 2.0', (tester) async {
    store.data['c2/u1'] = const CourseEnrollment(
      userId: 'u1',
      progressPercentage: 30,
      paid: true,
    );
    await _pumpView(tester, access, width: 320, height: 640, textScale: 2.0);
    await _settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('My courses'), findsOneWidget);
    await _dispose(tester);

    await _pumpView(
      tester,
      access,
      categoryId: 'sirat',
      width: 320,
      height: 640,
      textScale: 2.0,
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(EmptyState), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('lays out right-to-left in dark mode without errors', (
    tester,
  ) async {
    store.data['c2/u1'] = const CourseEnrollment(
      userId: 'u1',
      progressPercentage: 30,
      paid: true,
    );
    await _pumpView(
      tester,
      access,
      direction: TextDirection.rtl,
      dark: true,
      width: 360,
    );
    await _settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('My courses'), findsOneWidget);
    expect(find.byType(CourseCard), findsNWidgets(2));

    await _dispose(tester);
  });
}
