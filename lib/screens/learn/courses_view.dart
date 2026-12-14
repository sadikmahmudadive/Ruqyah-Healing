import 'dart:async';

import 'package:flutter/material.dart';

import '../../localization/app_localizations.dart';
import '../../models/course_model.dart';
import '../../services/course_access_service.dart';
import '../../services/learn_content_source.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/animations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/illustrations/ruqyah_illustrations.dart';
import '../../widgets/learn/course_card.dart';
import '../../widgets/learn/learn_thumbnail.dart';
import '../../widgets/modern_card.dart';
import '../course_detail_screen.dart';

/// The paid side of Learn: a "My courses" strip for the courses the user
/// owns (with their progress), then a [CourseCard] for every course of the
/// chosen category (or all of them when [categoryId] is null).
///
/// This is a scrollable list that fills the space it is given, so place it
/// where it has a bounded height (for example inside an `Expanded`).
///
/// [onCounts] reports how many courses each category holds, counted over ALL
/// courses, after the first frame with data and whenever the data changes.
/// [access] defaults to [CourseAccessService.instance] and exists so tests can
/// inject a fake store.
class CoursesView extends StatefulWidget {
  const CoursesView({
    super.key,
    required this.categoryId,
    required this.onCounts,
    this.access,
  });

  final String? categoryId;
  final void Function(Map<String, int> counts) onCounts;
  final CourseAccessService? access;

  @override
  State<CoursesView> createState() => _CoursesViewState();
}

class _CoursesViewState extends State<CoursesView> {
  late final CourseAccessService _access =
      widget.access ?? CourseAccessService.instance;

  StreamSubscription<List<CourseModel>>? _sub;

  /// Null until the first emission, which is what the placeholders show for.
  List<CourseModel>? _courses;

  /// One enrollment subscription per course id, kept in step with [_courses].
  final Map<String, StreamSubscription<CourseEnrollment?>> _enrollmentSubs = {};
  final Map<String, CourseEnrollment?> _enrollments = {};

  @override
  void initState() {
    super.initState();
    _sub = LearnContentSource.instance.courses().listen(
      _onCourses,
      onError: (Object e) {
        debugPrint('CoursesView courses failed: $e');
        if (mounted && _courses == null) setState(() => _courses = const []);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    for (final s in _enrollmentSubs.values) {
      s.cancel();
    }
    super.dispose();
  }

  void _onCourses(List<CourseModel> courses) {
    if (!mounted) return;
    setState(() => _courses = courses);
    _watchEnrollments(courses);
    final counts = <String, int>{};
    for (final c in courses) {
      counts[c.categoryId] = (counts[c.categoryId] ?? 0) + 1;
    }
    // Never call the parent while it may be building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onCounts(counts);
    });
  }

  void _watchEnrollments(List<CourseModel> courses) {
    final ids = {for (final c in courses) c.courseId};
    for (final id in _enrollmentSubs.keys.toList()) {
      if (!ids.contains(id)) {
        _enrollmentSubs.remove(id)?.cancel();
        _enrollments.remove(id);
      }
    }
    for (final id in ids) {
      _enrollmentSubs.putIfAbsent(
        id,
        () => _access.enrollment(id).listen(
          (e) {
            if (mounted) setState(() => _enrollments[id] = e);
          },
          onError: (Object e) =>
              debugPrint('CoursesView enrollment $id failed: $e'),
        ),
      );
    }
  }

  bool _owned(CourseModel c) =>
      CourseAccessService.isUnlocked(_enrollments[c.courseId]);

  void _open(CourseModel course, {bool autoPreview = false}) {
    Navigator.of(context).push(
      AppPageRoute.sharedAxis(
        CourseDetailScreen(
          course: course,
          autoPreview: autoPreview,
          access: _access,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _courses;
    if (all == null) return const _LoadingList();

    final shown = all
        .where(
          (c) => widget.categoryId == null || c.categoryId == widget.categoryId,
        )
        .toList();

    if (shown.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: EmptyState(
            kind: FlatIllustrationKind.certificate,
            title: context.tr('no_courses_title'),
            message: context.tr('no_courses_message'),
          ),
        ),
      );
    }

    final owned = shown.where(_owned).toList();
    final hasStrip = owned.isNotEmpty;

    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 120),
      itemCount: shown.length + (hasStrip ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) {
        if (hasStrip) {
          if (i == 0) {
            return FadeSlideIn(
              child: _MyCoursesStrip(
                courses: owned,
                progressOf: (c) =>
                    _enrollments[c.courseId]?.progressPercentage ?? 0,
                onOpen: _open,
              ),
            );
          }
          i -= 1;
        }
        final course = shown[i];
        return CourseCard(
          course: course,
          owned: _owned(course),
          onTap: () => _open(course),
          onPreview: () => _open(course, autoPreview: true),
        );
      },
    );
  }
}

class _MyCoursesStrip extends StatelessWidget {
  const _MyCoursesStrip({
    required this.courses,
    required this.progressOf,
    required this.onOpen,
  });

  final List<CourseModel> courses;
  final double Function(CourseModel) progressOf;
  final void Function(CourseModel) onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.tr('my_courses'),
          style: AppType.title.copyWith(color: context.textPrimary),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < courses.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                _OwnedCourseTile(
                  course: courses[i],
                  progress: progressOf(courses[i]),
                  onTap: () => onOpen(courses[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _OwnedCourseTile extends StatelessWidget {
  const _OwnedCourseTile({
    required this.course,
    required this.progress,
    required this.onTap,
  });

  final CourseModel course;

  /// Percent complete, 0 to 100.
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final percent = progress.clamp(0, 100).round();
    final accent = context.isDarkMode
        ? AppColors.lightMint
        : AppColors.primaryGreen;
    return SizedBox(
      width: 240,
      child: Semantics(
        button: true,
        child: ModernCard(
          onTap: onTap,
          padding: const EdgeInsets.all(10),
          radius: 16,
          child: Row(
            children: [
              LearnThumbnail(
                categoryId: course.categoryId,
                thumbnailUrl: course.thumbnailUrl,
                width: 52,
                height: 52,
                radius: 12,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      course.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: percent / 100,
                              minHeight: 5,
                              color: accent,
                              backgroundColor: context.cardBorder,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context
                              .tr('percent_value')
                              .replaceAll('{n}', '$percent'),
                          style: AppType.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 120),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (_, _) => const ShimmerBox(height: 260, radius: 20),
    );
  }
}
