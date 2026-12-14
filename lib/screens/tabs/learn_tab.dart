import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_localizations.dart';
import '../../services/course_access_service.dart';
import '../../services/learn_progress_service.dart';
import '../../theme/app_gradients.dart';
import '../../theme/app_theme.dart';
import '../../widgets/animations/animations.dart';
import '../../widgets/illustrations/ruqyah_illustrations.dart';
import '../../widgets/islamic_pattern.dart';
import '../../widgets/learn/category_row.dart';
import '../../widgets/learn/learn_switch.dart';
import '../../widgets/modern_card.dart';
import '../community_screen.dart';
import '../learn/courses_view.dart';
import '../learn/learn_free_view.dart';

export '../../widgets/learn/learn_switch.dart' show LearnSide;

/// The Learn tab: a header with the Learn / Courses switch, the community
/// banner and the shared category row, then the active side's view.
///
/// The selected category is kept when the side changes. [initialSide] lets
/// the Services "Courses" card open the tab on the paid side. [access] and
/// [progress] default to the app-wide services and exist so tests can inject
/// their own.
class LearnTab extends StatefulWidget {
  const LearnTab({
    super.key,
    this.initialSide = LearnSide.learn,
    this.access,
    this.progress,
  });

  final LearnSide initialSide;
  final CourseAccessService? access;
  final LearnProgressService? progress;

  @override
  State<LearnTab> createState() => _LearnTabState();
}

class _LearnTabState extends State<LearnTab> {
  late LearnSide _side = widget.initialSide;
  String? _categoryId;
  Map<String, int> _lessonCounts = const {};
  Map<String, int> _courseCounts = const {};

  void _setSide(LearnSide side) {
    if (side == _side) return;
    HapticFeedback.selectionClick();
    setState(() => _side = side);
  }

  void _setCategory(String? id) {
    HapticFeedback.selectionClick();
    setState(() => _categoryId = id);
  }

  void _onLessonCounts(Map<String, int> counts) {
    if (mounted) setState(() => _lessonCounts = counts);
  }

  void _onCourseCounts(Map<String, int> counts) {
    if (mounted) setState(() => _courseCounts = counts);
  }

  @override
  Widget build(BuildContext context) {
    final learn = _side == LearnSide.learn;
    final view = learn
        ? LearnFreeView(
            categoryId: _categoryId,
            onCounts: _onLessonCounts,
            progress: widget.progress,
          )
        : CoursesView(
            categoryId: _categoryId,
            onCounts: _onCourseCounts,
            access: widget.access,
          );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: context.pageBg,
        body: Column(
          children: [
            _Header(side: _side, onSide: _setSide),
            // The list below needs a bounded height; the banner and category
            // row scroll away with it so large text still leaves room.
            Expanded(
              child: NestedScrollView(
                headerSliverBuilder: (context, _) => [
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsetsDirectional.fromSTEB(16, 16, 16, 4),
                      child: _CommunityBanner(),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 4),
                      child: CategoryRow(
                        selectedId: _categoryId,
                        onSelected: _setCategory,
                        counts: learn ? _lessonCounts : _courseCounts,
                        countNoun: context.tr(
                          learn ? 'lessons_count_noun' : 'courses_count_noun',
                        ),
                      ),
                    ),
                  ),
                ],
                body: KeyedSubtree(
                  key: ValueKey(_side),
                  child: FadeSlideIn(duration: AppMotion.base, child: view),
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
  const _Header({required this.side, required this.onSide});

  final LearnSide side;
  final ValueChanged<LearnSide> onSide;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Container(
      padding: EdgeInsetsDirectional.only(
        top: MediaQuery.paddingOf(context).top + 12,
        bottom: 18,
        start: 20,
        end: 20,
      ),
      foregroundDecoration: IslamicPatternDecoration(),
      decoration: BoxDecoration(
        gradient: AppGradients.headerGradient(context),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (canPop) ...[
                IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).maybePop();
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.15),
                  ),
                  icon: const BackButtonIcon(),
                  color: Colors.white,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr('learning'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('learning_sub'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.lightMint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LearnSwitch(side: side, onChanged: onSide),
        ],
      ),
    );
  }
}

class _CommunityBanner extends StatelessWidget {
  const _CommunityBanner();

  void _open(BuildContext context) {
    HapticFeedback.selectionClick();
    Navigator.of(context)
        .push(AppPageRoute.sharedAxis(const CommunityScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // With very large text the illustration would squeeze the copy into a
    // sliver, so it steps aside.
    final roomy = MediaQuery.textScalerOf(context).scale(10) <= 13;
    return Semantics(
      button: true,
      child: ModernCard(
        onTap: () => _open(context),
        padding: const EdgeInsets.all(12),
        radius: 18,
        color: dark ? AppColors.darkContainerBg : AppColors.tintMint,
        child: Row(
          children: [
            if (roomy) ...[
              const FlatIllustration(
                kind: FlatIllustrationKind.community,
                size: 48,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.tr('community_dua_title'),
                    style: AppType.body.copyWith(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.tr('community_dua_sub'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.caption.copyWith(
                      color: context.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              size: 24,
              color: context.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
