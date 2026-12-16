import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
