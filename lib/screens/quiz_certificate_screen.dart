import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../models/course_model.dart';
import '../services/course_access_service.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';
import '../widgets/app_toast.dart';
import '../widgets/modern_card.dart';
import '../widgets/skeletons.dart';

/// How long the learner has to answer each quiz question.
const int kQuizSecondsPerQuestion = 30;

/// The quiz and certificate of one paid course.
///
/// Runs the course's own [Quiz] questions one at a time, each against a
/// [kQuizSecondsPerQuestion] clock. When it runs out the quiz moves on (the
/// last question submits), and an unanswered question counts as wrong.
/// Opening this screen starts no clock: an attempt begins on "Start quiz" or
/// on the result card's retake. A learner gets [kQuizMaxAttempts] attempts,
/// each counted as it starts, and the best score is kept. A score of at least
/// [kQuizPassPercent] is saved with [CourseAccessService.saveExamResult]; the
/// certificate card, preview and download appear only when
/// [CourseAccessService.certificateEligible] holds. Otherwise a locked state
/// names what is missing: sign-in, purchase, lessons left, a passing score,
/// or a quiz at all.
///
/// Reachable only from a course (the course player); no free Learn screen
/// links here. [access] defaults to [CourseAccessService.instance] and exists
/// so tests can inject a fake store.
class QuizCertificateScreen extends StatefulWidget {
  const QuizCertificateScreen({super.key, required this.course, this.access});

  final CourseModel course;
  final CourseAccessService? access;

  @override
  State<QuizCertificateScreen> createState() => _QuizCertificateScreenState();
}

enum _Load { loading, ready, failed }

/// One finished attempt.
class _Attempt {
  const _Attempt(this.correct, this.total);

  final int correct;
  final int total;

  /// Rounded down, so a score just under the pass mark (69.2%) never reads
  /// as a pass.
  int get percent => total == 0 ? 0 : correct * 100 ~/ total;

  bool get passed => percent >= kQuizPassPercent;
}

class _QuizCertificateScreenState extends State<QuizCertificateScreen>
    with SingleTickerProviderStateMixin {
  late final CourseAccessService _access =
      widget.access ?? CourseAccessService.instance;

  /// Every answerable question of every quiz in the course, in order.
  late final List<QuizQuestion> _questions = widget.course.quizQuestions;

  StreamSubscription<CourseEnrollment?>? _sub;
  _Load _load = _Load.loading;
  CourseEnrollment? _enrollment;

  /// Runs from 0 to 1 over one question's time. Preserved, because the
  /// system's reduce-motion setting would otherwise cut it to a fraction.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: kQuizSecondsPerQuestion),
    animationBehavior: AnimationBehavior.preserve,
  );

  /// Index of the question [_clock] is timing, or null when it is stopped.
  int? _timedIndex;

  /// Whether an attempt is in progress.
  bool _taking = false;

  /// Attempts started here, so the UI does not wait on the stream.
  int _usedHere = 0;
  int _index = 0;
  late List<int?> _answers = List<int?>.filled(_questions.length, null);
  _Attempt? _result;

  /// Best score this screen has attempted, saved or not, for "score so far".
  int? _bestAttempt;

  /// Best score this screen has saved, so the UI does not wait on the stream.
  int? _savedHere;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _clock.addStatusListener((status) {
      if (status == AnimationStatus.completed) _timeUp();
    });
    _subscribe();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _sub = null;
    _clock.dispose();
    super.dispose();
  }

  /// Listens to the enrollment. Sets fields directly; callers outside
  /// initState wrap it in setState.
  void _subscribe() {
    _sub?.cancel();
    _load = _Load.loading;
    try {
      _sub = _access
          .enrollment(widget.course.courseId)
          .listen(
            (e) {
              if (!mounted) return;
              setState(() {
                _enrollment = e;
                _load = _Load.ready;
              });
              _syncClock();
            },
            onError: (Object e) {
              debugPrint('QuizCertificateScreen enrollment failed: $e');
              if (!mounted) return;
              setState(() => _load = _Load.failed);
              _syncClock();
            },
            onDone: () {
              // A stream that ends without a value means "not enrolled".
              if (!mounted || _load != _Load.loading) return;
              setState(() => _load = _Load.ready);
            },
          );
    } catch (e) {
      debugPrint('QuizCertificateScreen enrollment failed: $e');
      _load = _Load.failed;
    }
  }

  void _retryLoad() {
    HapticFeedback.lightImpact();
    setState(_subscribe);
    _syncClock();
  }

  /// The stored enrollment with any score saved here folded in.
  CourseEnrollment? get _merged {
    final e = _enrollment;
    final saved = _savedHere;
    if (e == null || saved == null) return e;
    if ((e.examScore ?? -1) >= saved) return e;
    return CourseEnrollment(
      userId: e.userId,
      progressPercentage: e.progressPercentage,
      completedLessons: e.completedLessons,
      examScore: saved,
      quizAttempts: e.quizAttempts,
      certificateIssued: e.certificateIssued,
      certificatePdfUrl: e.certificatePdfUrl,
      paid: e.paid,
      purchasedAt: e.purchasedAt,
      paymentRef: e.paymentRef,
    );
  }

  void _choose(int option) {
    if (_result != null) return;
    HapticFeedback.selectionClick();
    setState(() => _answers[_index] = option);
  }

  /// Whether this learner may take the quiz right now.
  bool get _quizOpen =>
      _load == _Load.ready &&
      _questions.isNotEmpty &&
      _access.isSignedIn &&
      CourseAccessService.isUnlocked(_merged);

  int get _attemptsLeft {
    final stored = _enrollment?.quizAttempts ?? 0;
    final used = stored > _usedHere ? stored : _usedHere;
    return used >= kQuizMaxAttempts ? 0 : kQuizMaxAttempts - used;
  }

  /// The best score this screen knows of, saved or only attempted here.
  int? get _bestScore {
    final saved = _merged?.examScore;
    final session = _bestAttempt;
    if (saved == null) return session;
    if (session == null) return saved;
    return saved > session ? saved : session;
  }

  /// Starts a full clock for a newly shown question and stops it when no
  /// question is on screen. Called after every change that could do either.
  void _syncClock() {
    if (!_quizOpen || !_taking) {
      _clock.stop();
      _timedIndex = null;
    } else if (_timedIndex != _index) {
      _timedIndex = _index;
      _clock.forward(from: 0);
    }
  }

  /// Begins an attempt, first or second, and counts it.
  void _start() {
    // Hidden while a score is saving; also guards a double tap.
    if (_taking || _saving || _attemptsLeft == 0) return;
    HapticFeedback.lightImpact();
    final used = kQuizMaxAttempts - _attemptsLeft;
    setState(() {
      _usedHere = used + 1;
      _taking = true;
      _result = null;
      _index = 0;
      _answers = List<int?>.filled(_questions.length, null);
    });
    _syncClock();
    _recordAttempt();
  }

  /// Not awaited by [_start]: offline, a write only completes once the server
  /// has it, and the quiz must not wait for that.
  Future<void> _recordAttempt() async {
    try {
      await _access.recordQuizAttempt(widget.course);
    } catch (e) {
      debugPrint('QuizCertificateScreen could not record the attempt: $e');
    }
  }

  void _timeUp() {
    if (!mounted || _timedIndex == null) return;
    if (_index + 1 < _questions.length) {
      setState(() => _index++);
      _syncClock();
    } else {
      _finish();
    }
  }

  void _next() {
    if (_answers[_index] == null || _index + 1 >= _questions.length) return;
    HapticFeedback.lightImpact();
    setState(() => _index++);
    _syncClock();
  }

  void _submit() {
    if (_answers[_index] == null) return;
    HapticFeedback.lightImpact();
    _finish();
  }

  /// Scores the attempt. Questions that timed out unanswered count as wrong.
  void _finish() {
    // Guards a double tap: the second tap lands before the rebuild.
    if (!_taking) return;
    var correct = 0;
    for (var i = 0; i < _questions.length; i++) {
      if (_answers[i] == _questions[i].correctIndex) correct++;
    }
    final attempt = _Attempt(correct, _questions.length);
    final best = _bestAttempt;
    setState(() {
      _taking = false;
      _result = attempt;
      _bestAttempt = best == null || attempt.percent > best
          ? attempt.percent
          : best;
    });
    _syncClock();
    if (attempt.passed) _save(attempt.percent);
  }

  Future<void> _save(int percent) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _access.saveExamResult(widget.course, percent);
      if (!mounted) return;
      final saved = _savedHere;
      setState(() {
        _savedHere = saved == null || percent > saved ? percent : saved;
      });
    } catch (e) {
      debugPrint('QuizCertificateScreen could not save the score: $e');
      if (!mounted) return;
      AppToast.show(
        context,
        title: context.tr('quiz_score_not_saved'),
        message: context.tr('quiz_score_not_saved_message'),
        type: ToastType.error,
      );
    } finally {
      _saving = false;
      if (mounted) setState(() {});
    }
  }

  void _download() {
    HapticFeedback.lightImpact();
    AppToast.show(
      context,
      title: context.tr('certificate_downloading_title'),
      message: context.tr('certificate_downloading_message'),
      type: ToastType.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: context.systemOverlayStyle,
        title: Text(
          context.tr('quiz_screen_title'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.title.copyWith(color: context.textPrimary),
        ),
      ),
      body: SafeArea(top: false, child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    switch (_load) {
      case _Load.loading:
        return const SkeletonPage();
      case _Load.failed:
        return _LoadFailed(onRetry: _retryLoad);
      case _Load.ready:
        break;
    }

    final course = widget.course;
    final enrollment = _merged;
    final eligible = CourseAccessService.certificateEligible(
      course,
      enrollment,
    );
    final signedIn = _access.isSignedIn;
    final paid = signedIn && CourseAccessService.isUnlocked(enrollment);
    final canQuiz = paid && _questions.isNotEmpty;
    final result = _result;

    final children = <Widget>[
      Text(
        course.title,
        style: AppType.title.copyWith(
          fontSize: 20,
          height: 1.3,
          color: context.textPrimary,
        ),
      ),
      const SizedBox(height: 16),
    ];

    final left = _attemptsLeft;
    final best = _bestScore;
    // Nothing is left to improve on a full score.
    final canStart = canQuiz && left > 0 && (best ?? 0) < 100;
    final resultCard = result == null
        ? null
        : _ResultCard(
            result: result,
            best: best ?? result.percent,
            attemptsLeft: left,
            saving: _saving,
            onRetake: canStart && !_saving ? _start : null,
            onRetrySave: result.passed && !_saving && _savedHere == null
                ? () => _save(result.percent)
                : null,
          );
    final startCard = _StartCard(attemptsLeft: left, onStart: _start);

    if (_taking && canQuiz) {
      // The attempt has the screen to itself, above any locked reasons.
      final card = FadeSlideIn(
        key: ValueKey('quiz_question_$_index'),
        child: _QuestionCard(
          question: _questions[_index],
          number: _index + 1,
          total: _questions.length,
          selected: _answers[_index],
          saving: _saving,
          clock: _clock,
          onChoose: _choose,
          onNext: _index + 1 < _questions.length ? _next : null,
          onSubmit: _index + 1 == _questions.length ? _submit : null,
        ),
      );
      children.add(card);
    } else if (eligible) {
      final score = enrollment?.examScore ?? 0;
      children.addAll([
        if (resultCard != null) ...[resultCard, const SizedBox(height: 20)],
        FadeSlideIn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _EligibleRow(),
              const SizedBox(height: 12),
              _CertificateCard(course: course, score: score),
              const SizedBox(height: 16),
              _DownloadButton(onPressed: _download),
            ],
          ),
        ),
        if (resultCard == null && canStart) ...[
          const SizedBox(height: 20),
          startCard,
        ],
      ]);
    } else {
      children.add(
        _LockedCard(
          items: _missing(context, enrollment, signedIn: signedIn, paid: paid),
        ),
      );
      if (canQuiz) {
        children.add(const SizedBox(height: 20));
        if (resultCard != null) {
          children.add(resultCard);
        } else if (canStart) {
          children.add(startCard);
        } else if (left == 0) {
          children.add(const _NoAttemptsCard());
        }
      }
    }

    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 32),
      children: children,
    );
  }

  /// What still stands between the learner and the certificate.
  List<_Missing> _missing(
    BuildContext context,
    CourseEnrollment? e, {
    required bool signedIn,
    required bool paid,
  }) {
    final course = widget.course;
    final lessons = course.allLessons;
    final items = <_Missing>[];

    if (!signedIn) {
      items.add(
        _Missing(Icons.login_rounded, context.tr('certificate_need_sign_in')),
      );
    } else if (!paid) {
      items.add(
        _Missing(
          Icons.lock_outline_rounded,
          context.tr('certificate_need_purchase'),
        ),
      );
    }

    if (lessons.isEmpty) {
      items.add(
        _Missing(Icons.menu_book_outlined, context.tr('course_no_lessons')),
      );
    } else if (paid) {
      final done = e?.completedLessons ?? const <String>[];
      final left = [
        for (final l in lessons)
          if (!done.contains(l.lessonId)) l.title,
      ];
      if (left.isNotEmpty) {
        items.add(
          _Missing(
            Icons.play_lesson_outlined,
            context
                .tr('certificate_lessons_left')
                .replaceAll('{n}', '${left.length}'),
            details: left,
          ),
        );
      }
    }

    if (_questions.isEmpty) {
      items.add(
        _Missing(Icons.quiz_outlined, context.tr('certificate_no_quiz')),
      );
    } else if (paid) {
      final saved = e?.examScore;
      final session = _bestAttempt;
      final best = saved == null
          ? session
          : (session == null || saved >= session ? saved : session);
      if (best == null || best < kQuizPassPercent) {
        final text = best == null
            ? context.tr('certificate_quiz_needed')
            : context
                  .tr('certificate_quiz_best')
                  .replaceAll('{score}', '$best');
        items.add(
          _Missing(
            Icons.quiz_outlined,
            text.replaceAll('{pass}', '$kQuizPassPercent'),
          ),
        );
      }
    }
    return items;
  }
}

/// One reason the certificate is locked, with optional detail lines.
class _Missing {
  const _Missing(this.icon, this.text, {this.details = const []});

  final IconData icon;
  final String text;
  final List<String> details;
}

Color _accentGreen(BuildContext context) =>
    context.isDarkMode ? AppColors.lightMint : AppColors.primaryGreen;

Color _accentGold(BuildContext context) =>
    context.isDarkMode ? AppColors.accentGoldSoft : const Color(0xFF8A6417);

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        Icon(Icons.cloud_off_rounded, size: 40, color: context.textSecondary),
        const SizedBox(height: 12),
        Text(
          context.tr('quiz_load_failed'),
          textAlign: TextAlign.center,
          style: AppType.body.copyWith(color: context.textPrimary),
        ),
        const SizedBox(height: 16),
        Center(
          child: OutlinedButton(
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(minimumSize: const Size(120, 48)),
            child: Text(context.tr('retry'), textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }
}

class _LockedCard extends StatelessWidget {
  const _LockedCard({required this.items});

  final List<_Missing> items;

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_rounded, color: _accentGold(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('certificate_locked_title'),
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            context.tr('certificate_locked_intro'),
            style: AppType.caption.copyWith(color: context.textSecondary),
          ),
          for (final item in items) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(item.icon, size: 18, color: context.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.text,
                        style: AppType.caption.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.textPrimary,
                        ),
                      ),
                      for (final d in item.details)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(top: 4),
                          child: Text(
                            d,
                            style: AppType.caption.copyWith(
                              color: context.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.number,
    required this.total,
    required this.selected,
    required this.saving,
    required this.clock,
    required this.onChoose,
    required this.onNext,
    required this.onSubmit,
  });

  final QuizQuestion question;
  final int number;
  final int total;
  final int? selected;
  final bool saving;
  final Animation<double> clock;
  final ValueChanged<int> onChoose;
  final VoidCallback? onNext;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final green = _accentGreen(context);
    final answered = selected != null;
    final isLast = onSubmit != null;
    return ModernCard(
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context
                .tr('quiz_question_of')
                .replaceAll('{n}', '$number')
                .replaceAll('{total}', '$total'),
            style: AppType.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: _accentGold(context),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: number / total,
              minHeight: 4,
              backgroundColor: context.cardBorder,
              color: green,
            ),
          ),
          const SizedBox(height: 12),
          _TimeLeft(clock: clock),
          const SizedBox(height: 12),
          Text(
            question.question,
            style: AppType.body.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.35,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < question.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _OptionTile(
                text: question.options[i],
                selected: selected == i,
                onTap: () => onChoose(i),
              ),
            ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: !answered || saving ? null : (onSubmit ?? onNext),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              context.tr(isLast ? 'quiz_submit' : 'quiz_next'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// Offers an attempt, so the learner chooses when the clock runs.
class _StartCard extends StatelessWidget {
  const _StartCard({required this.attemptsLeft, required this.onStart});

  final int attemptsLeft;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.timer_outlined, color: _accentGold(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context
                      .tr('quiz_timer_intro')
                      .replaceAll('{n}', '$kQuizSecondsPerQuestion'),
                  style: AppType.body.copyWith(color: context.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _attemptsText(context, attemptsLeft),
            style: AppType.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('quiz_attempt_rule'),
            style: AppType.caption.copyWith(color: context.textSecondary),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onStart,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(context.tr('quiz_start'), textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

String _attemptsText(BuildContext context, int left) => context
    .tr('quiz_attempts_left')
    .replaceAll('{n}', '$left')
    .replaceAll('{max}', '$kQuizMaxAttempts');

/// Shown to a learner who used every attempt without reaching the certificate.
class _NoAttemptsCard extends StatelessWidget {
  const _NoAttemptsCard();

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      radius: 16,
      child: Text(
        context.tr('quiz_no_attempts'),
        style: AppType.body.copyWith(color: context.textPrimary),
      ),
    );
  }
}

/// The current question's countdown: seconds left and a draining bar, both
/// turning red for the last ten seconds.
class _TimeLeft extends StatelessWidget {
  const _TimeLeft({required this.clock});

  final Animation<double> clock;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: clock,
      builder: (context, _) {
        const total = kQuizSecondsPerQuestion * 1000;
        final left = (total * (1 - clock.value)).round();
        final seconds = (left / 1000).ceil();
        final tone = seconds <= 10
            ? Theme.of(context).colorScheme.error
            : _accentGreen(context);
        return Row(
          children: [
            Icon(Icons.timer_outlined, size: 18, color: tone),
            const SizedBox(width: 6),
            Text(
              context.tr('quiz_seconds_left').replaceAll('{n}', '$seconds'),
              style: AppType.caption.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: tone,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: 1 - clock.value,
                  minHeight: 6,
                  backgroundColor: context.cardBorder,
                  color: tone,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final green = _accentGreen(context);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected
            ? green.withValues(alpha: context.isDarkMode ? 0.16 : 0.08)
            : context.pageBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? green : context.cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 20,
                    color: selected ? green : context.cardBorderStrong,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text,
                      style: AppType.body.copyWith(
                        fontSize: 13.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: selected ? green : context.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.best,
    required this.attemptsLeft,
    required this.saving,
    required this.onRetake,
    this.onRetrySave,
  });

  final _Attempt result;
  final int best;
  final int attemptsLeft;
  final bool saving;
  final VoidCallback? onRetake;
  final VoidCallback? onRetrySave;

  @override
  Widget build(BuildContext context) {
    final passed = result.passed;
    final tone = passed ? _accentGreen(context) : _accentGold(context);
    final String message;
    if (saving) {
      message = context.tr('quiz_saving');
    } else if (onRetrySave != null) {
      message = context.tr('quiz_score_not_saved_message');
    } else if (result.percent < best && best >= kQuizPassPercent) {
      message = context.tr('quiz_best_kept').replaceAll('{score}', '$best');
    } else if (passed) {
      message = context.tr('quiz_passed_message');
    } else if (attemptsLeft == 0) {
      message = context.tr('quiz_no_attempts');
    } else {
      message = context
          .tr('quiz_failed_message')
          .replaceAll('{pass}', '$kQuizPassPercent');
    }
    return ModernCard(
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                passed ? Icons.verified_rounded : Icons.refresh_rounded,
                color: tone,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr(
                    passed ? 'quiz_passed_title' : 'quiz_failed_title',
                  ),
                  style: AppType.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('percent_value').replaceAll('{n}', '${result.percent}'),
            style: AppType.display.copyWith(color: tone),
          ),
          const SizedBox(height: 4),
          Text(
            context
                .tr('quiz_correct_of')
                .replaceAll('{correct}', '${result.correct}')
                .replaceAll('{total}', '${result.total}'),
            style: AppType.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: AppType.caption.copyWith(color: context.textSecondary),
          ),
          if (onRetake != null) ...[
            const SizedBox(height: 8),
            Text(
              _attemptsText(context, attemptsLeft),
              style: AppType.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
          ],
          if (onRetrySave != null) _button(context, 'retry', onRetrySave!),
          if (onRetake != null)
            _button(
              context,
              passed ? 'quiz_improve' : 'quiz_retry',
              onRetake!,
            ),
        ],
      ),
    );
  }

  Widget _button(BuildContext context, String key, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(context.tr(key), textAlign: TextAlign.center),
      ),
    );
  }
}

class _EligibleRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final green = _accentGreen(context);
    return Row(
      children: [
        Icon(Icons.check_circle_outline_rounded, color: green, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            context.tr('certificate_eligible'),
            style: AppType.caption.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: green,
            ),
          ),
        ),
      ],
    );
  }
}

class _CertificateCard extends StatelessWidget {
  const _CertificateCard({required this.course, required this.score});

  final CourseModel course;
  final int score;

  String _learnerName(BuildContext context) {
    final user = FirebaseService.currentUser;
    final display = user?.displayName;
    if (display != null && display.isNotEmpty) return display;
    final email = user?.email;
    if (email != null && email.isNotEmpty) return email.split('@').first;
    return context.tr('certificate_learner');
  }

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.accentGold;
    final green = _accentGreen(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: gold.withValues(alpha: 0.6), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(width: 24, height: 1, color: gold),
              const SizedBox(width: 6),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: gold, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Container(width: 24, height: 1, color: gold),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('certificate_heading'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Cinzel',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: green,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context
                .tr('certificate_certify')
                .replaceAll('{name}', _learnerName(context)),
            textAlign: TextAlign.center,
            style: AppType.caption.copyWith(
              fontSize: 11,
              color: context.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Container(height: 1, color: context.cardBorder),
          const SizedBox(height: 12),
          Text(
            course.title,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 12,
            runSpacing: 10,
            children: [
              if (course.instructorName.isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      course.instructorName,
                      style: AppType.caption.copyWith(
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      context.tr('certificate_instructor'),
                      style: AppType.caption.copyWith(
                        fontSize: 10.5,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  context.tr('certificate_score').replaceAll('{n}', '$score'),
                  style: AppType.caption.copyWith(
                    fontWeight: FontWeight.w700,
                    color: green,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DownloadButton extends StatelessWidget {
  const _DownloadButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.download_rounded, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              context.tr('certificate_download'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
