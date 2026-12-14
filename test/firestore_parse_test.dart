import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/data/course_samples.dart';
import 'package:ruqyahhealing/data/learn_samples.dart';
import 'package:ruqyahhealing/models/course_model.dart';
import 'package:ruqyahhealing/models/learn_lesson_model.dart';
import 'package:ruqyahhealing/services/course_access_service.dart';
import 'package:ruqyahhealing/services/firestore_parse.dart';
import 'package:ruqyahhealing/services/learn_content_source.dart';

void main() {
  group('parseDocs', () {
    test('skips a malformed lesson and keeps the good ones', () {
      final lessons = parseDocs<LearnLesson>([
        (id: 'a', data: {'title': 'A', 'order': 1}),
        (id: 'bad', data: {'title': 'Bad', 'order': 'x'}),
        (id: 'b', data: {'title': 'B', 'order': 2}),
      ], LearnLesson.fromMap);
      expect(lessons.map((l) => l.id), ['a', 'b']);
    });

    test('skips a malformed course and keeps the good ones', () {
      final courses = parseDocs<CourseModel>([
        (id: 'c1', data: {'title': 'One', 'price_bdt': 1200}),
        (id: 'bad', data: {'title': 'Bad', 'price_bdt': 'free'}),
        (id: 'c2', data: {'title': 'Two'}),
      ], CourseModel.fromMap);
      expect(courses.map((c) => c.courseId), ['c1', 'c2']);
      expect(courses.first.priceBdt, 1200.0);
    });

    test('all docs malformed gives an empty list', () {
      final lessons = parseDocs<LearnLesson>([
        (id: 'x', data: {'order': 'x'}),
        (id: 'y', data: {'duration_minutes': 'long'}),
      ], LearnLesson.fromMap);
      expect(lessons, isEmpty);
    });

    test(
      'an all-malformed snapshot still shows the samples, not a blank screen',
      () async {
        final source = LearnContentSource(
          lessons: () => Stream.value(
            parseDocs<LearnLesson>([
              (id: 'x', data: {'order': 'x'}),
            ], LearnLesson.fromMap),
          ),
          courses: () => Stream.value(
            parseDocs<CourseModel>([
              (id: 'bad', data: {'price_bdt': 'free'}),
            ], CourseModel.fromMap),
          ),
        );
        expect(await source.lessons().first, kSampleLearnLessons);
        expect(await source.courses().first, kSampleCourses);
      },
    );
  });

  group('fromMap robustness', () {
    test('accepts doubles where ints are stored', () {
      final q = QuizQuestion.fromMap({
        'options': ['a', 'b'],
        'correct_index': 1.0,
      });
      expect(q.correctIndex, 1);
      final e = CourseEnrollment.fromMap({'exam_score': 80.0});
      expect(e.examScore, 80);
    });

    test('valid data parses as before', () {
      final e = CourseEnrollment.fromMap({
        'user_id': 'u1',
        'progress_percentage': 50,
        'exam_score': 75,
        'paid': true,
      });
      expect(e.examScore, 75);
      expect(e.progressPercentage, 50.0);
      expect(e.paid, isTrue);
      final l = LearnLesson.fromMap({'order': 3, 'kind': 'article'}, 'id1');
      expect(l.order, 3);
      expect(l.kind, LearnLessonKind.article);
    });
  });

  group('LearnLesson.compareByOrder', () {
    LearnLesson lesson(String id, int order) => LearnLesson(
      id: id,
      title: id,
      categoryId: 'quran',
      kind: LearnLessonKind.video,
      order: order,
    );

    test('ties on order are broken by id, deterministically', () {
      final a = [lesson('c', 1), lesson('b', 1), lesson('z', 0), lesson('a', 1)]
        ..sort(LearnLesson.compareByOrder);
      final b = [lesson('a', 1), lesson('z', 0), lesson('c', 1), lesson('b', 1)]
        ..sort(LearnLesson.compareByOrder);
      expect(a.map((l) => l.id), ['z', 'a', 'b', 'c']);
      expect(b.map((l) => l.id), ['z', 'a', 'b', 'c']);
    });
  });

  group('CourseModel.hasQuiz', () {
    CourseModel course(List<Quiz> quizzes) => CourseModel(
      courseId: 'c',
      title: 't',
      description: '',
      instructorId: 'i',
      priceBdt: 100,
      syllabus: const [
        SyllabusModule(
          moduleId: 'm',
          moduleTitle: 'm',
          lessons: [Lesson(lessonId: 'l1', title: 'l1', videoUrl: '')],
        ),
      ],
      quizzes: quizzes,
    );

    const noOptions = QuizQuestion(
      qId: 'q0',
      question: 'Empty?',
      options: [],
      correctIndex: 0,
    );
    const answerable = QuizQuestion(
      qId: 'q1',
      question: 'Pick one',
      options: ['a', 'b'],
      correctIndex: 0,
    );

    test('false with no quizzes, empty quizzes, or option-less questions', () {
      expect(course(const []).hasQuiz, isFalse);
      expect(
        course(const [Quiz(quizId: 'q', title: 'q', questions: [])]).hasQuiz,
        isFalse,
      );
      expect(
        course(const [
          Quiz(quizId: 'q', title: 'q', questions: [noOptions]),
        ]).hasQuiz,
        isFalse,
      );
    });

    test('true with one answerable question; quizQuestions filters', () {
      final c = course(const [
        Quiz(quizId: 'q', title: 'q', questions: [noOptions, answerable]),
      ]);
      expect(c.hasQuiz, isTrue);
      expect(c.quizQuestions, [answerable]);
    });

    test('certificateEligible needs an answerable question', () {
      const done = CourseEnrollment(
        userId: 'u',
        progressPercentage: 100,
        completedLessons: ['l1'],
        examScore: 100,
        paid: true,
      );
      final optionless = course(const [
        Quiz(quizId: 'q', title: 'q', questions: [noOptions]),
      ]);
      final real = course(const [
        Quiz(quizId: 'q', title: 'q', questions: [answerable]),
      ]);
      expect(
        CourseAccessService.certificateEligible(optionless, done),
        isFalse,
      );
      expect(CourseAccessService.certificateEligible(real, done), isTrue);
    });
  });
}
