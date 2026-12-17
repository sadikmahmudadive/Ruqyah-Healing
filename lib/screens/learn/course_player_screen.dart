import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_localizations.dart';
import '../../models/course_model.dart';
import '../../services/course_access_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/animations.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/learn/course_video_player.dart';
import '../../widgets/modern_card.dart';
import '../course_detail_screen.dart';
import '../quiz_certificate_screen.dart';

/// Full playback of an owned course's lessons.
///
/// When a video plays to its end the lesson is marked complete through
/// [CourseAccessService.markLessonComplete] (once per lesson, even if the end
/// is reported again). Once every lesson is complete a "Take the quiz" card
/// appears, if the course has a quiz ([CourseModel.hasQuiz]). After a passing
/// score the card offers the certificate instead. Below the player, the
/// course's lessons can be switched between.
///
/// [access] defaults to [CourseAccessService.instance] and exists so tests
/// can inject a fake store.
class CoursePlayerScreen extends StatefulWidget {
  const CoursePlayerScreen({
    super.key,
    required this.course,
    required this.lesson,
    this.access,
  });

  final CourseModel course;
  final Lesson lesson;
  final CourseAccessService? access;

  @override
  State<CoursePlayerScreen> createState() => _CoursePlayerScreenState();
}

class _CoursePlayerScreenState extends State<CoursePlayerScreen> {
  late final CourseAccessService _access =
      widget.access ?? CourseAccessService.instance;

  late Lesson _current = widget.lesson;

  StreamSubscription<CourseEnrollment?>? _sub;
  CourseEnrollment? _enrollment;

  /// Lessons this screen has saved as complete, so the UI does not wait on
  /// the enrollment stream.
  final Set<String> _savedHere = {};

  /// Lessons whose save is in flight, so a repeated end does not save twice.
  final Set<String> _saving = {};

  @override
  void initState() {
    super.initState();
    try {
      _sub = _access.enrollment(widget.course.courseId).listen(
        (e) {
          if (!mounted) return;
          setState(() => _enrollment = e);
        },
        onError: (Object e) =>
            debugPrint('CoursePlayerScreen enrollment failed: $e'),
      );
    } catch (e) {
      debugPrint('CoursePlayerScreen enrollment failed: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _sub = null;
    super.dispose();
  }

  Set<String> get _completed => {
    ...?_enrollment?.completedLessons,
    ..._savedHere,
  };

  bool get _allDone {
    final lessons = widget.course.allLessons;
    if (lessons.isEmpty) return false;
    final done = _completed;
    return lessons.every((l) => done.contains(l.lessonId));
  }

  bool get _passed {
    final score = _enrollment?.examScore;
    return score != null && score >= kQuizPassPercent;
  }

  Future<void> _onEnded(Lesson lesson) async {
    final id = lesson.lessonId;
    if (_completed.contains(id) || !_saving.add(id)) return;
    try {
      await _access.markLessonComplete(widget.course, id);
      if (!mounted) return;
      setState(() => _savedHere.add(id));
    } catch (e) {
      debugPrint('CoursePlayerScreen could not save $id: $e');
      if (!mounted) return;
      AppToast.show(
        context,
        title: context.tr('course_progress_not_saved'),
        message: context.tr('course_progress_not_saved_message'),
        type: ToastType.error,
      );
    } finally {
      _saving.remove(id);
    }
  }

  void _select(Lesson lesson) {
    if (lesson.lessonId == _current.lessonId) return;
    HapticFeedback.selectionClick();
    setState(() => _current = lesson);
  }

  /// A lesson whose video url is blank or unparsable can never play to its
  /// end, so it gets a manual "Mark as complete" button instead.
  static bool _hasNoVideo(Lesson lesson) {
    final raw = lesson.videoUrl.trim();
    return raw.isEmpty || Uri.tryParse(raw) == null;
  }

  void _openQuiz() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      AppPageRoute.sharedAxis(
        QuizCertificateScreen(course: widget.course, access: _access),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final lessons = course.allLessons;
    final lesson = _current;
    final index = lessons.indexWhere((l) => l.lessonId == lesson.lessonId);
    final next = index >= 0 && index + 1 < lessons.length
        ? lessons[index + 1]
        : null;
    final completed = _completed;
    final allDone = _allDone;

    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          course.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.title.copyWith(color: context.textPrimary),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 24),
          children: [
            CourseVideoPlayer(
              // Keyed so switching lessons starts a fresh player.
              key: ValueKey('course_video_${lesson.lessonId}'),
              url: lesson.videoUrl,
              title: lesson.title,
              onEnded: () => _onEnded(lesson),
            ),
            if (_hasNoVideo(lesson) && !completed.contains(lesson.lessonId)) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const ValueKey('lesson_mark_complete'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _onEnded(lesson);
                },
                icon: const Icon(Icons.check_rounded, size: 20),
                label: Text(
                  context.tr('lesson_mark_complete'),
                  textAlign: TextAlign.center,
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (index >= 0)
              Text(
                context
                    .tr('course_lesson_position')
                    .replaceAll('{n}', '${index + 1}')
                    .replaceAll('{total}', '${lessons.length}'),
                style: AppType.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: context.textSecondary,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              lesson.title,
              style: AppType.title.copyWith(
                fontSize: 20,
                height: 1.3,
                color: context.textPrimary,
              ),
            ),
            if (completed.contains(lesson.lessonId)) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      context.tr('lesson_done'),
                      style: AppType.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: context.isDarkMode
                            ? AppColors.lightMint
                            : AppColors.success,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (allDone && course.hasQuiz) ...[
              const SizedBox(height: 16),
              FadeSlideIn(
                child: _QuizCard(passed: _passed, onPressed: _openQuiz),
              ),
            ] else if (next != null) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => _select(next),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        context.tr('next_lesson'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, size: 20),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              context
                  .tr('course_lessons_done')
                  .replaceAll(
                    '{done}',
                    '${lessons.where((l) => completed.contains(l.lessonId)).length}',
                  )
                  .replaceAll('{total}', '${lessons.length}'),
              style: AppType.title.copyWith(
                fontSize: 16,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ModernCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              radius: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < lessons.length; i++)
                    CourseLessonRow(
                      number: i + 1,
                      lesson: lessons[i],
                      locked: false,
                      done: completed.contains(lessons[i].lessonId),
                      current: lessons[i].lessonId == lesson.lessonId,
                      onTap: () => _select(lessons[i]),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.passed, required this.onPressed});

  /// Whether the quiz is passed, so the certificate is ready.
  final bool passed;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: dark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.workspace_premium_rounded,
                color: dark
                    ? AppColors.accentGoldSoft
                    : const Color(0xFF8A6417),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr(
                        passed
                            ? 'course_certificate_ready_title'
                            : 'course_all_done_title',
                      ),
                      style: AppType.body.copyWith(
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr(
                        passed
                            ? 'course_certificate_ready_message'
                            : 'course_all_done_message',
                      ),
                      style: AppType.caption.copyWith(
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onPressed,
            icon: passed ? const Icon(Icons.download_rounded, size: 20) : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            label: Text(
              context.tr(passed ? 'certificate_download' : 'course_take_quiz'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
