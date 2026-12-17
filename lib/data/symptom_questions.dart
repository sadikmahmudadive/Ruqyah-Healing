/// The pre-assessments offered in the journal, and how they are scored.
///
/// The result only says which areas show more signs, to help the user and the
/// practitioner know where to start. It is not a diagnosis, and the levels are
/// not clinically validated. To change questions, edit these lists.
library;

class AssessmentArea {
  final String name;
  final List<String> questions;

  const AssessmentArea(this.name, this.questions);
}

class Assessment {
  final String title;
  final String advice;
  final List<AssessmentArea> areas;

  const Assessment(this.title, {required this.advice, required this.areas});

  List<String> get questions => [for (final area in areas) ...area.questions];
}

/// Points are 2, 1 and 0 in this order.
const kSymptomAnswers = ['Yes', 'Sometimes', 'No'];

const _lowMood = 'Have you felt low or hopeless?';
const _breathing = 'Has your heart raced or have you felt short of breath?';
const _voices = 'Have you heard or seen things that others around you did not?';
const _lostTime = 'Have there been periods you could not remember afterwards?';

const _seeDoctorForThis =
    'Please tell a doctor about this soon. It can have a medical cause.';

/// Shown with the result when the question is not answered "No".
const kUrgentAdvice = {
  _lowMood:
      'If you feel you might harm yourself, contact your local emergency '
      'services or someone you trust right now.',
  _breathing:
      'Chest pain or trouble breathing needs medical care straight away.',
  _voices: _seeDoctorForThis,
  _lostTime: _seeDoctorForThis,
};

const kAssessments = [
  Assessment(
    'Health check',
    advice: 'Share this with your doctor, who can find the cause.',
    areas: [
      AssessmentArea('Sleep', [
        'Have you had trouble falling asleep this week?',
        'Have you woken up often during the night?',
        'Have upsetting dreams disturbed your sleep?',
        'Have you felt tired after a full night in bed?',
      ]),
      AssessmentArea('Mood and worry', [
        'Have you felt anxious or restless?',
        _lowMood,
        'Have you been more irritable than usual?',
        'Has it been hard to concentrate?',
      ]),
      AssessmentArea('Body', [
        'Have you had headaches?',
        'Have you had pain elsewhere in your body?',
        'Has your appetite changed?',
        _breathing,
        'Have you felt weak or low in energy?',
      ]),
      AssessmentArea('Worship and daily life', [
        'Has it been hard to keep up your daily prayers?',
        'Have you been avoiding family or friends?',
        'Has it been hard to do your usual work or study?',
      ]),
    ],
  ),
  Assessment(
    'Ruqyah screening',
    advice:
        'Only a qualified raqi can assess this further. See a doctor too: '
        'these signs often have medical causes.',
    areas: [
      AssessmentArea('Evil eye', [
        'Did your health or work suddenly decline after praise or attention?',
        'Do you yawn or tear up heavily while hearing Quran recitation?',
        'Have you felt a heaviness or tiredness you cannot explain?',
        'Have you suddenly lost interest in something you did well?',
      ]),
      AssessmentArea('Magic', [
        'Has a strong dislike for your spouse or family appeared suddenly?',
        'Have you had stomach trouble with no cause found?',
        'Have others noticed a sudden change in your behaviour?',
        'Have you found knots, writings or unfamiliar objects hidden near you?',
      ]),
      AssessmentArea('Jinn', [
        'Do you feel strong distress or lose control during recitation?',
        _lostTime,
        _voices,
        'Do you have repeated frightening dreams of animals or being chased?',
      ]),
      AssessmentArea('Waswas', [
        'Do doubts make you repeat your wudu or prayer?',
        'Do unwanted thoughts about faith trouble you?',
        'Do you check or wash things far more than needed?',
        'Is it hard to drop a worry even when you know it is unlikely?',
      ]),
    ],
  ),
];

class AreaScore {
  final String name;
  final int score;
  final int max;

  const AreaScore(this.name, this.score, this.max);

  /// None for no points, Low under 35%, Moderate under 65%, otherwise High.
  String get level {
    if (score == 0) return 'None';
    if (score * 100 < max * 35) return 'Low';
    if (score * 100 < max * 65) return 'Moderate';
    return 'High';
  }

  String get summary => '$name: $level signs ($score/$max)';
}

/// [answers] follows the order of [Assessment.questions].
List<AreaScore> scoreAssessment(Assessment assessment, List<String> answers) {
  var next = 0;
  return [
    for (final area in assessment.areas)
      AreaScore(
        area.name,
        area.questions.fold(0, (total, _) {
          final points = 2 - kSymptomAnswers.indexOf(answers[next++]);
          return total + points;
        }),
        area.questions.length * 2,
      ),
  ];
}

/// Marks a journal entry as a saved assessment.
const kAssessmentMark = '(pre-assessment, not a diagnosis)';

/// The journal entry text for one completed assessment.
String assessmentRecord(Assessment assessment, List<String> answers) {
  final questions = assessment.questions;
  return [
    '${assessment.title} $kAssessmentMark',
    for (final area in scoreAssessment(assessment, answers)) area.summary,
    '',
    for (var i = 0; i < answers.length; i++) '• ${questions[i]} ${answers[i]}',
  ].join('\n');
}
