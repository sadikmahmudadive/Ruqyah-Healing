import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../models/course_model.dart';
import '../models/learn_category.dart';
import '../services/course_access_service.dart';
import '../theme/app_gradients.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';
import '../widgets/learn/course_card.dart';
import '../widgets/learn/course_video_player.dart';
import '../widgets/learn/learn_thumbnail.dart';
import '../widgets/learn/purchase_sheet.dart';
import '../widgets/modern_card.dart';
import 'learn/course_player_screen.dart';

enum _DetailTab { curriculum, overview, instructor }

/// One paid course: a preview card on top, then Curriculum / Overview /
/// Instructor tabs, and a sticky bottom bar with **Unlock for Tk X** (not
/// owned) or **Continue** (owned).
///
/// Not owned: the preview card is a locked [CourseVideoPlayer] (10 seconds,
/// then the Unlock card) and every lesson shows a lock and cannot be opened.
/// Owned: lessons open [CoursePlayerScreen]. Free Learn lessons never come
/// here; this screen is for paid courses only.
///
/// [autoPreview] loads the preview player straight away instead of waiting
/// for a tap on the preview card. [access] defaults to
/// [CourseAccessService.instance] and exists so tests can inject a fake store.
class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({
    super.key,
    required this.course,
    this.autoPreview = false,
    this.access,
  });

  final CourseModel course;
  final bool autoPreview;
  final CourseAccessService? access;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  late final CourseAccessService _access =
      widget.access ?? CourseAccessService.instance;

  StreamSubscription<CourseEnrollment?>? _sub;
  CourseEnrollment? _enrollment;

  /// Set when the purchase sheet reports success, so the bar flips to
  /// Continue even if the enrollment stream is slow to catch up.
  bool _purchased = false;

  late bool _previewStarted = widget.autoPreview;
  _DetailTab _tab = _DetailTab.curriculum;

  bool get _owned => _purchased || CourseAccessService.isUnlocked(_enrollment);

  @override
  void initState() {
    super.initState();
    _watchEnrollment();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _sub = null;
    super.dispose();
  }

  void _watchEnrollment() {
    try {
      _sub = _access.enrollment(widget.course.courseId).listen(
        (e) {
          if (!mounted) return;
          setState(() => _enrollment = e);
        },
        onError: (Object e) =>
            debugPrint('CourseDetailScreen enrollment failed: $e'),
      );
    } catch (e) {
      // Treated as not owned: the course can still be browsed.
      debugPrint('CourseDetailScreen enrollment failed: $e');
    }
  }

  Future<void> _unlock() async {
    HapticFeedback.lightImpact();
    final paid = await showPurchaseSheet(
      context,
      widget.course,
      access: _access,
    );
    if (paid && mounted) setState(() => _purchased = true);
  }

  void _openLesson(Lesson lesson) {
    if (!_owned) return;
    HapticFeedback.selectionClick();
    Navigator.of(context).push(
      AppPageRoute.sharedAxis(
        CoursePlayerScreen(
          course: widget.course,
          lesson: lesson,
          access: _access,
        ),
      ),
    );
  }

  /// The first lesson not yet completed, else the last lesson (where the quiz
  /// is offered), else null for a course without lessons.
  Lesson? get _resumeLesson {
    final lessons = widget.course.allLessons;
    if (lessons.isEmpty) return null;
    final done = _enrollment?.completedLessons ?? const <String>[];
    for (final l in lessons) {
      if (!done.contains(l.lessonId)) return l;
    }
    return lessons.last;
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final owned = _owned;
    final resume = _resumeLesson;

    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          learnCategoryById(course.categoryId)?.title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.title.copyWith(color: context.textPrimary),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 24),
              children: [
                _buildPreview(owned, resume),
                const SizedBox(height: 16),
                FadeSlideIn(child: _Header(course: course)),
                const SizedBox(height: 16),
                _Tabs(
                  selected: _tab,
                  onSelect: (t) {
                    HapticFeedback.selectionClick();
                    setState(() => _tab = t);
                  },
                ),
                const SizedBox(height: 14),
                switch (_tab) {
                  _DetailTab.curriculum => _Curriculum(
                    course: course,
                    owned: owned,
                    completed:
                        _enrollment?.completedLessons ?? const <String>[],
                    onOpen: _openLesson,
                  ),
                  _DetailTab.overview => _Overview(course: course),
                  _DetailTab.instructor => _Instructor(course: course),
                },
              ],
            ),
          ),
          _BottomBar(
            owned: owned,
            priceLabel: CourseCard.priceLabel(course.priceBdt),
            onUnlock: _unlock,
            onContinue: resume == null ? null : () => _openLesson(resume),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview(bool owned, Lesson? resume) {
    final course = widget.course;
    if (!owned && _previewStarted) {
      return CourseVideoPlayer(
        key: ValueKey('preview_${course.courseId}'),
        url: course.previewUrl,
        locked: true,
        priceLabel: CourseCard.priceLabel(course.priceBdt),
        onUnlock: _unlock,
        title: course.title,
        // The player only exists once the preview was asked for (autoPreview
        // or a tap on the poster), so it starts playing straight away.
        autoPlay: true,
      );
    }
    final label = owned
        ? context.tr('continue')
        : context
              .tr('preview_seconds')
              .replaceAll('{n}', '${kPreviewLimit.inSeconds}');
    return _PosterCard(
      course: course,
      label: label,
      // Owned: the bottom bar already says Continue, so the play button
      // carries the label for screen readers only.
      showLabel: !owned,
      onTap: owned
          ? (resume == null ? null : () => _openLesson(resume))
          : () => setState(() => _previewStarted = true),
    );
  }
}

/// The course thumbnail with a play button, shown before the preview loads
/// and, for an owned course, as a shortcut back into the lessons.
class _PosterCard extends StatelessWidget {
  const _PosterCard({
    required this.course,
    required this.label,
    required this.showLabel,
    required this.onTap,
  });

  final CourseModel course;
  final String label;
  final bool showLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          fit: StackFit.expand,
          children: [
            LearnThumbnail(
              categoryId: course.categoryId,
              thumbnailUrl: course.thumbnailUrl,
              radius: 14,
            ),
            const ColoredBox(color: Color(0x59000000)),
            if (onTap != null)
              Center(
                child: PressScale(
                  onTap: onTap,
                  child: Semantics(
                    button: true,
                    label: label,
                    excludeSemantics: true,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.3,
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: 48,
                            minWidth: 48,
                          ),
                          padding: showLabel
                              ? const EdgeInsetsDirectional.fromSTEB(
                                  12,
                                  8,
                                  16,
                                  8,
                                )
                              : const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 26,
                              ),
                              if (showLabel) ...[
                                const SizedBox(width: 6),
                                Text(
                                  label,
                                  style: AppType.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final lessons = course.allLessons.length;
    final meta = AppType.caption.copyWith(
      fontWeight: FontWeight.w600,
      color: context.textSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          course.title,
          style: AppType.title.copyWith(
            fontSize: 22,
            height: 1.25,
            color: context.textPrimary,
          ),
        ),
        if (course.instructorName.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Flexible(
                child: Text(
                  course.instructorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(color: context.textSecondary),
                ),
              ),
              if (course.isInstructorVerified) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.verified_rounded,
                  size: 16,
                  color: AppColors.info,
                ),
              ],
            ],
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (course.rating > 0 || course.reviewCount > 0)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: AppColors.accentGold,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    course.rating.toStringAsFixed(1),
                    style: meta.copyWith(color: context.textPrimary),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '(${course.reviewCount})',
                    style: meta.copyWith(color: context.textMuted),
                  ),
                ],
              ),
            if (course.level.isNotEmpty) Text(course.level, style: meta),
            if (lessons > 0)
              Text(
                context.tr('lessons_count').replaceAll('{n}', '$lessons'),
                style: meta,
              ),
          ],
        ),
      ],
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelect});

  final _DetailTab selected;
  final ValueChanged<_DetailTab> onSelect;

  static String _key(_DetailTab t) => switch (t) {
    _DetailTab.curriculum => 'course_tab_curriculum',
    _DetailTab.overview => 'course_tab_overview',
    _DetailTab.instructor => 'course_tab_instructor',
  };

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final accent = context.isDarkMode
        ? AppColors.lightMint
        : AppColors.primaryGreen;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.cardBorder)),
      ),
      child: Row(
        children: [
          for (final t in _DetailTab.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: t == selected,
                child: InkWell(
                  onTap: () => onSelect(t),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              context.tr(_key(t)),
                              maxLines: 1,
                              style: AppType.body.copyWith(
                                fontWeight: t == selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: t == selected
                                    ? accent
                                    : context.textMuted,
                              ),
                            ),
                          ),
                        ),
                        AnimatedOpacity(
                          opacity: t == selected ? 1 : 0,
                          duration: reduceMotion
                              ? Duration.zero
                              : AppMotion.fast,
                          child: Container(
                            height: 2.5,
                            margin: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Curriculum extends StatelessWidget {
  const _Curriculum({
    required this.course,
    required this.owned,
    required this.completed,
    required this.onOpen,
  });

  final CourseModel course;
  final bool owned;
  final List<String> completed;
  final ValueChanged<Lesson> onOpen;

  @override
  Widget build(BuildContext context) {
    final lessons = course.allLessons;
    if (lessons.isEmpty) {
      return _Note(
        icon: Icons.video_library_outlined,
        text: context.tr('course_no_lessons'),
      );
    }
    final done = lessons.where((l) => completed.contains(l.lessonId)).length;
    var number = 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (owned) ...[
          _Progress(done: done, total: lessons.length),
          const SizedBox(height: 12),
        ],
        for (final module in course.syllabus)
          if (module.lessons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ModernCard(
                padding: const EdgeInsets.symmetric(vertical: 8),
                radius: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (module.moduleTitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          14,
                          6,
                          14,
                          6,
                        ),
                        child: Text(
                          module.moduleTitle,
                          style: AppType.body.copyWith(
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                      ),
                    for (final lesson in module.lessons)
                      CourseLessonRow(
                        number: ++number,
                        lesson: lesson,
                        locked: !owned,
                        done: completed.contains(lesson.lessonId),
                        onTap: owned ? () => onOpen(lesson) : null,
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final accent = context.isDarkMode
        ? AppColors.lightMint
        : AppColors.primaryGreen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context
              .tr('course_lessons_done')
              .replaceAll('{done}', '$done')
              .replaceAll('{total}', '$total'),
          style: AppType.caption.copyWith(
            fontWeight: FontWeight.w600,
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 6,
            color: accent,
            backgroundColor: context.cardBorder,
          ),
        ),
      ],
    );
  }
}

/// One lesson in a curriculum list. A locked lesson shows a lock and cannot
/// be tapped ([onTap] null); a done lesson shows a tick.
class CourseLessonRow extends StatelessWidget {
  const CourseLessonRow({
    super.key,
    required this.number,
    required this.lesson,
    required this.locked,
    required this.done,
    this.current = false,
    this.onTap,
  });

  final int number;
  final Lesson lesson;
  final bool locked;
  final bool done;
  final bool current;
  final VoidCallback? onTap;

  static String duration(int seconds) {
    final m = seconds ~/ 60;
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.isDarkMode
        ? AppColors.lightMint
        : AppColors.primaryGreen;
    final IconData icon;
    final Color iconColor;
    if (locked) {
      icon = Icons.lock_outline_rounded;
      iconColor = context.textMuted;
    } else if (done) {
      icon = Icons.check_circle_rounded;
      iconColor = AppColors.success;
    } else {
      icon = Icons.play_circle_outline_rounded;
      iconColor = current ? accent : context.textSecondary;
    }
    final row = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 14, 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              lesson.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppType.body.copyWith(
                fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                color: locked
                    ? context.textSecondary
                    : (current ? accent : context.textPrimary),
              ),
            ),
          ),
          if (lesson.durationSeconds > 0) ...[
            const SizedBox(width: 8),
            Text(
              duration(lesson.durationSeconds),
              style: AppType.caption.copyWith(color: context.textMuted),
            ),
          ],
        ],
      ),
    );
    final label = [
      '$number. ${lesson.title}',
      if (locked) context.tr('course_lesson_locked'),
      if (done) context.tr('lesson_done'),
    ].join(', ');
    return Semantics(
      key: const ValueKey('course_lesson_row'),
      button: onTap != null,
      selected: current,
      label: label,
      excludeSemantics: true,
      child: onTap == null
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: row,
            )
          : InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: row,
              ),
            ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final description = course.description.trim();
    final lessons = course.allLessons.length;
    final body = AppType.body.copyWith(height: 1.6, color: context.textPrimary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (description.isNotEmpty)
          Text(description, style: body)
        else
          _Note(
            icon: Icons.notes_rounded,
            text: context.tr('course_no_overview'),
          ),
        const SizedBox(height: 16),
        Text(
          context.tr('course_whats_included'),
          style: AppType.title.copyWith(
            fontSize: 16,
            color: context.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        if (lessons > 0)
          _Bullet(
            icon: Icons.play_circle_outline_rounded,
            text: context.tr('lessons_count').replaceAll('{n}', '$lessons'),
          ),
        _Bullet(
          icon: Icons.workspace_premium_rounded,
          text: context.tr('certificate_on_completion'),
        ),
      ],
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: context.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppType.body.copyWith(color: context.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _Instructor extends StatelessWidget {
  const _Instructor({required this.course});

  final CourseModel course;

  @override
  Widget build(BuildContext context) {
    final name = course.instructorName.trim();
    if (name.isEmpty) {
      return _Note(
        icon: Icons.person_outline_rounded,
        text: context.tr('course_instructor_unknown'),
      );
    }
    return ModernCard(
      padding: const EdgeInsets.all(14),
      radius: 16,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: AppGradients.headerGradient(context),
              shape: BoxShape.circle,
            ),
            child: Text(
              name.characters.first.toUpperCase(),
              textScaler: TextScaler.noScaling,
              style: AppType.title.copyWith(color: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: AppType.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                      ),
                    ),
                    if (course.isInstructorVerified) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: AppColors.info,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('course_instructor_role'),
                  style: AppType.caption.copyWith(color: context.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: context.textMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppType.body.copyWith(color: context.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.owned,
    required this.priceLabel,
    required this.onUnlock,
    required this.onContinue,
  });

  final bool owned;
  final String priceLabel;
  final VoidCallback onUnlock;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final label = owned
        ? context.tr('continue')
        : context.tr('unlock_for').replaceAll('{price}', priceLabel);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.cardBg,
        border: Border(top: BorderSide(color: context.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 16, 10),
          child: FilledButton(
            onPressed: owned ? onContinue : onUnlock,
            style: FilledButton.styleFrom(
              backgroundColor: owned
                  ? AppColors.primaryGreen
                  : AppColors.accentGold,
              foregroundColor: owned
                  ? Colors.white
                  : AppColors.primaryDarkGreen,
              minimumSize: const Size.fromHeight(52),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  owned ? Icons.play_arrow_rounded : Icons.lock_open_rounded,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
