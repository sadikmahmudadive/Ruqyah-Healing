import 'dart:async';

import 'package:flutter/material.dart';

import '../../localization/app_localizations.dart';
import '../../models/course_model.dart';
import '../../screens/signin_screen.dart';
import '../../services/course_access_service.dart';
import '../../theme/app_theme.dart';
import '../animations/animations.dart';
import '../app_toast.dart';
import 'course_card.dart';
import 'learn_thumbnail.dart';

/// How the purchase sheet was closed.
enum _Outcome { paid, signInNeeded, failed }

/// Opens the bottom sheet that unlocks [course] through the mocked payment.
///
/// Returns true only when the purchase was saved. A signed-out user is sent
/// to [SignInScreen] and nothing is written; a failed write shows an error
/// toast with Retry (which opens the sheet again) and returns false. Closing
/// the sheet without paying returns false.
///
/// [access] defaults to [CourseAccessService.instance] and exists so tests
/// can inject a fake store.
Future<bool> showPurchaseSheet(
  BuildContext context,
  CourseModel course, {
  CourseAccessService? access,
}) async {
  final service = access ?? CourseAccessService.instance;
  final outcome = await showModalBottomSheet<_Outcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PurchaseSheet(course: course, access: service),
  );
  if (!context.mounted) return outcome == _Outcome.paid;

  switch (outcome) {
    case _Outcome.paid:
      AppToast.show(
        context,
        title: context.tr('purchase_success_title'),
        message: context
            .tr('purchase_success_message')
            .replaceAll('{title}', course.title),
        type: ToastType.success,
      );
      return true;
    case _Outcome.signInNeeded:
      unawaited(
        Navigator.of(context)
            .push(AppPageRoute.sharedAxis(const SignInScreen())),
      );
      return false;
    case _Outcome.failed:
      AppToast.show(
        context,
        title: context.tr('purchase_failed_title'),
        message: context.tr('purchase_failed_message'),
        type: ToastType.error,
        actionLabel: context.tr('retry'),
        onAction: () {
          if (context.mounted) {
            unawaited(showPurchaseSheet(context, course, access: access));
          }
        },
      );
      return false;
    case null:
      return false;
  }
}

enum _Stage { idle, paying, done }

class _PurchaseSheet extends StatefulWidget {
  const _PurchaseSheet({required this.course, required this.access});

  final CourseModel course;
  final CourseAccessService access;

  @override
  State<_PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<_PurchaseSheet> {
  /// How long the check stays on screen before the sheet closes.
  static const Duration _successHold = Duration(milliseconds: 900);

  _Stage _stage = _Stage.idle;

  Future<void> _pay() async {
    if (_stage != _Stage.idle) return;
    setState(() => _stage = _Stage.paying);
    try {
      await widget.access.purchase(widget.course);
    } on SignInRequiredException {
      if (mounted) Navigator.of(context).pop(_Outcome.signInNeeded);
      return;
    } catch (e) {
      debugPrint('Purchase failed: $e');
      if (mounted) Navigator.of(context).pop(_Outcome.failed);
      return;
    }
    if (!mounted) return;
    setState(() => _stage = _Stage.done);
    await Future<void>.delayed(_successHold);
    if (mounted) Navigator.of(context).pop(_Outcome.paid);
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final price = CourseCard.priceLabel(course.priceBdt);
    final lessons = course.allLessons.length;
    final dark = context.isDarkMode;

    return PopScope(
      canPop: _stage == _Stage.idle,
      child: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: context.cardBorder)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.cardBorderStrong,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('unlock_for').replaceAll('{price}', price),
                        style: AppType.title.copyWith(
                          color: context.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('close'),
                      onPressed: _stage == _Stage.idle
                          ? () => Navigator.of(context).pop()
                          : null,
                      icon: Icon(
                        Icons.close_rounded,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _Summary(course: course, lessons: lessons),
                const SizedBox(height: 14),
                _TestPaymentNote(dark: dark),
                const SizedBox(height: 16),
                _stage == _Stage.done
                    ? const _SuccessCheck()
                    : _PayButton(
                        label: context
                            .tr('pay_price')
                            .replaceAll('{price}', price),
                        busy: _stage == _Stage.paying,
                        onPressed: _pay,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.course, required this.lessons});

  final CourseModel course;
  final int lessons;

  @override
  Widget build(BuildContext context) {
    final muted = AppType.caption.copyWith(color: context.textSecondary);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LearnThumbnail(
            categoryId: course.categoryId,
            thumbnailUrl: course.thumbnailUrl,
            width: 72,
            height: 72,
            radius: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  course.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: context.textPrimary,
                  ),
                ),
                if (course.instructorName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    course.instructorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if (lessons > 0)
                      _IconText(
                        icon: Icons.play_circle_outline_rounded,
                        text: context
                            .tr('lessons_count')
                            .replaceAll('{n}', '$lessons'),
                      ),
                    _IconText(
                      icon: Icons.workspace_premium_rounded,
                      text: context.tr('certificate_on_completion'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: context.textMuted),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: AppType.caption.copyWith(color: context.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _TestPaymentNote extends StatelessWidget {
  const _TestPaymentNote({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dark
            ? AppColors.info.withValues(alpha: 0.14)
            : AppColors.tintMist,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.info,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.tr('test_payment'),
                  style: AppType.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('test_payment_note'),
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

class _PayButton extends StatelessWidget {
  const _PayButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.primaryGreen.withValues(alpha: 0.7),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: busy
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(child: Text(context.tr('paying'))),
              ],
            )
          : Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}

/// A check that pops in with scale and opacity only, or simply appears when
/// the platform asks for reduced motion.
class _SuccessCheck extends StatelessWidget {
  const _SuccessCheck();

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Semantics(
      liveRegion: true,
      label: context.tr('purchase_success_title'),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
        duration: reduceMotion ? Duration.zero : AppMotion.slow,
        curve: AppMotion.expressive,
        builder: (context, t, child) => Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 34,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              context.tr('purchase_success_title'),
              textAlign: TextAlign.center,
              style: AppType.body.copyWith(
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
