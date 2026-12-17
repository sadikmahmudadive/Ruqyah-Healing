import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/data/symptom_questions.dart';
import 'package:ruqyahhealing/screens/patient_journals_screen.dart';
import 'package:ruqyahhealing/screens/symptom_journal_screen.dart';
import 'package:ruqyahhealing/services/symptom_journal.dart';

const patient = JournalUser(uid: 'p1', name: 'Amina', role: 'patient');
const doctor = JournalUser(uid: 'd1', name: 'Dr. Karim', role: 'doctor');

class FakeJournal implements JournalRepository {
  FakeJournal(this.user, [this.stored = const []]);

  final JournalUser? user;
  final List<JournalEntry> stored;
  final log = <String>[];
  final grants = <JournalGrant>[];

  @override
  Future<JournalUser?> me() async => user;
  @override
  Stream<List<JournalEntry>> entries(String patientUid) =>
      Stream.value(stored);
  @override
  Future<void> addEntry(String p, String text, JournalUser a) async =>
      log.add('add $p "$text" by ${a.uid}');
  @override
  Future<void> editEntry(String p, String id, String text, JournalUser e) async =>
      log.add('edit $p $id "$text" by ${e.uid}');
  @override
  Future<void> deleteEntry(String p, String id) async =>
      log.add('delete $p $id');
  @override
  Future<String> shareCode(JournalUser practitioner) async => 'ABCD2345';
  @override
  Future<JournalUser?> findByCode(String code) async =>
      code == 'ABCD2345' ? doctor : null;
  @override
  Future<void> grant(JournalUser p, JournalUser d) async =>
      log.add('grant ${p.uid} ${d.uid}');
  @override
  Future<void> revoke(String p, String d) async => log.add('revoke $p $d');
  @override
  Stream<List<JournalGrant>> grantedBy(String uid) => Stream.value(grants);
  @override
  Stream<List<JournalGrant>> grantedTo(String uid) => Stream.value(grants);
}

JournalEntry entry() => JournalEntry(
  id: 'e1',
  text: 'Headache at night',
  authorName: 'Amina',
  authorRole: 'patient',
  createdAt: DateTime.utc(2026, 12, 1),
  updatedAt: DateTime.utc(2026, 12, 1),
  updatedByName: 'Amina',
);

void main() {
  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pumpAndSettle();
  }

  testWidgets('asks a guest to sign in', (tester) async {
    await show(tester, SymptomJournalScreen(repository: FakeJournal(null)));
    expect(find.text('Sign in to keep a symptom journal.'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('patient adds an entry', (tester) async {
    final repo = FakeJournal(patient);
    await show(tester, SymptomJournalScreen(repository: repo));
    await tester.tap(find.text('Add symptom'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Poor sleep ');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.log, ['add p1 "Poor sleep" by p1']);
  });

  testWidgets('doctor edits and deletes a patient entry', (tester) async {
    final repo = FakeJournal(doctor, [entry()]);
    await show(
      tester,
      SymptomJournalScreen(
        patientUid: 'p1',
        patientName: 'Amina',
        repository: repo,
      ),
    );
    expect(find.byTooltip('Share with a doctor'), findsNothing);

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Migraine');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(repo.log, ['edit p1 e1 "Migraine" by d1']);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repo.log.last, 'delete p1 e1');
  });

  testWidgets('tapped answers are scored and stored', (tester) async {
    final repo = FakeJournal(patient);
    await show(tester, SymptomJournalScreen(repository: repo));
    await tester.tap(find.text('Take a pre-assessment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Health check'));
    await tester.pumpAndSettle();

    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('No');
    await tap('Back'); // change the first answer
    final check = kAssessments.first;
    final answers = [
      for (var i = 0; i < check.questions.length; i++) i < 4 ? 'Yes' : 'No',
    ];
    answers[5] = 'Sometimes'; // feeling low: must bring up urgent advice
    for (final answer in answers) {
      await tap(answer);
    }

    expect(repo.log, ['add p1 "${assessmentRecord(check, answers)}" by p1']);
    expect(find.text('Sleep: High signs (8/8)'), findsOneWidget);
    expect(find.text('Mood and worry: Low signs (1/8)'), findsOneWidget);
    expect(find.textContaining('might harm yourself'), findsOneWidget);
  });

  test('levels follow the share of points', () {
    String level(int score) => AreaScore('x', score, 8).level;
    expect([0, 2, 3, 5, 6, 8].map(level), [
      'None',
      'Low',
      'Moderate',
      'Moderate',
      'High',
      'High',
    ]);
  });

  test('every full record fits in one journal entry', () {
    for (final check in kAssessments) {
      final record = assessmentRecord(
        check,
        List.filled(check.questions.length, 'Sometimes'),
      );
      expect(record.length, lessThanOrEqualTo(kJournalMaxLength));
    }
  });

  testWidgets('answers stay hidden until asked for', (tester) async {
    final record = assessmentRecord(
      kAssessments.first,
      List.filled(kAssessments.first.questions.length, 'No'),
    );
    final saved = JournalEntry(
      id: 'e2',
      text: record,
      authorName: 'Amina',
      authorRole: 'patient',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
      updatedByName: 'Amina',
    );
    await show(
      tester,
      SymptomJournalScreen(repository: FakeJournal(patient, [saved])),
    );
    final answer = find.textContaining('• ', findRichText: true);
    expect(answer, findsNothing);
    await tester.tap(find.text('Show answers'));
    await tester.pumpAndSettle();
    expect(answer, findsOneWidget);
    expect(find.text('Hide answers'), findsOneWidget);
  });

  testWidgets('sharing needs confirmation', (tester) async {
    final repo = FakeJournal(patient);
    await show(tester, SymptomJournalScreen(repository: repo));
    await tester.tap(find.byTooltip('Share with a doctor'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abcd2345');
    await tester.tap(find.text('Add doctor'));
    await tester.pumpAndSettle();
    expect(find.text('Share with Dr. Karim?'), findsOneWidget);
    expect(repo.log, isEmpty);
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(repo.log, ['grant p1 d1']);
  });

  testWidgets('practitioner sees their code', (tester) async {
    await show(tester, PatientJournalsScreen(repository: FakeJournal(doctor)));
    expect(find.text('ABCD2345'), findsOneWidget);
    expect(find.text('No patient has shared yet.'), findsOneWidget);
  });
}
