import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/symptom_questions.dart';
import '../theme/app_theme.dart';
import '../widgets/modern_card.dart';

/// Lets the user pick an assessment, tap an answer to each question and see
/// the result. [onRecord] receives the text to store as soon as the last
/// question is answered.
class SymptomCheckScreen extends StatefulWidget {
  final ValueChanged<String> onRecord;

  const SymptomCheckScreen({super.key, required this.onRecord});

  @override
  State<SymptomCheckScreen> createState() => _SymptomCheckScreenState();
}

class _SymptomCheckScreenState extends State<SymptomCheckScreen> {
  Assessment? _assessment;
  final _answers = <String>[];

  bool get _done =>
      _assessment != null && _answers.length == _assessment!.questions.length;

  void _answer(String answer) {
    if (_done) return;
    HapticFeedback.selectionClick();
    setState(() => _answers.add(answer));
    if (_done) widget.onRecord(assessmentRecord(_assessment!, _answers));
  }

  void _back() {
    setState(() {
      if (_answers.isEmpty) {
        _assessment = null;
      } else {
        _answers.removeLast();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final assessment = _assessment;
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        title: Text(assessment?.title ?? 'Pre-assessment'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: assessment == null
            ? _choices()
            : _done
            ? _result(assessment)
            : _question(assessment),
      ),
    );
  }

  TextStyle get _muted => TextStyle(color: context.textSecondary);

  List<Widget> _choices() => [
    Text(
      'Choose one. Your answers and result are saved in your journal.',
      style: _muted,
    ),
    const SizedBox(height: 16),
    for (final assessment in kAssessments)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ModernCard(
          onTap: () => setState(() => _assessment = assessment),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                assessment.title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${assessment.areas.map((a) => a.name).join(', ')} · '
                '${assessment.questions.length} questions',
                style: _muted,
              ),
            ],
          ),
        ),
      ),
  ];

  List<Widget> _question(Assessment assessment) {
    final questions = assessment.questions;
    return [
      LinearProgressIndicator(value: _answers.length / questions.length),
      const SizedBox(height: 12),
      Text(
        'Question ${_answers.length + 1} of ${questions.length}',
        style: _muted,
      ),
      const SizedBox(height: 8),
      Text(
        questions[_answers.length],
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: context.textPrimary,
        ),
      ),
      const SizedBox(height: 20),
      for (final answer in kSymptomAnswers)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton(
            onPressed: () => _answer(answer),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(answer),
            ),
          ),
        ),
      TextButton(onPressed: _back, child: const Text('Back')),
    ];
  }

  List<Widget> _result(Assessment assessment) {
    final questions = assessment.questions;
    final urgent = {
      for (var i = 0; i < _answers.length; i++)
        if (_answers[i] != 'No' && kUrgentAdvice[questions[i]] != null)
          kUrgentAdvice[questions[i]]!,
    };
    return [
      Text(
        'This is not a diagnosis. It shows where to look first.',
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: context.textPrimary,
        ),
      ),
      const SizedBox(height: 12),
      for (final warning in urgent)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ModernCard(
            color: Theme.of(context).colorScheme.errorContainer,
            child: Text(
              warning,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onErrorContainer,
              ),
            ),
          ),
        ),
      for (final area in scoreAssessment(assessment, _answers))
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ModernCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  area.summary,
                  style: TextStyle(color: context.textPrimary),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: area.score / area.max),
              ],
            ),
          ),
        ),
      const SizedBox(height: 4),
      Text(assessment.advice, style: _muted),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Done'),
      ),
    ];
  }
}
