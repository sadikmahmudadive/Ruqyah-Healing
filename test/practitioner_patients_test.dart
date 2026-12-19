import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/practitioner/patients_tab.dart';
import 'package:ruqyahhealing/screens/symptom_journal_screen.dart';
import 'package:ruqyahhealing/services/symptom_journal.dart';

import 'support/fake_practitioner.dart';

const me = JournalUser(uid: 'p1', name: 'Ustadh Karim', role: 'raki');

JournalGrant grant(String uid, String name) => JournalGrant(
  patientUid: uid,
  patientName: name,
  practitionerUid: 'p1',
  practitionerName: 'Ustadh Karim',
  practitionerRole: 'raki',
);

class _CountingJournal extends FakePracticeJournal {
  _CountingJournal(super.user, {super.grants});
  int codeCalls = 0;
  @override
  Future<String> shareCode(JournalUser practitioner) {
    codeCalls++;
    return super.shareCode(practitioner);
  }
}

void main() {
  group('mergePatients', () {
    test('merges a grant and two appointments for one uid', () {
      final rows = mergePatients(
        [grant('u1', 'Amina K')],
        [
          appt('a', DateTime(2027, 1, 3, 9), patientId: 'u1', patient: 'Amina'),
          appt('b', DateTime(2027, 1, 5, 9), patientId: 'u1', patient: 'Amina'),
        ],
      );
      expect(rows, hasLength(1));
      expect(rows.single.name, 'Amina K');
      expect(rows.single.hasJournal, true);
      expect(rows.single.sessions, 2);
      expect(rows.single.lastSession, DateTime(2027, 1, 5, 9));
    });

    test('a booking-only patient has no journal', () {
      final rows = mergePatients(
        [],
        [appt('a', DateTime(2027, 1, 3), patientId: 'u2', patient: 'Bilal')],
      );
      expect(rows.single.hasJournal, false);
      expect(rows.single.name, 'Bilal');
    });

    test('cancelled appointments are not counted', () {
      final rows = mergePatients([], [
        appt('a', DateTime(2027, 1, 3), patientId: 'u2', status: 'cancelled'),
        appt('b', DateTime(2027, 1, 4), patientId: 'u2', status: 'confirmed'),
      ]);
      expect(rows.single.sessions, 1);
    });

    test('an unnamed booking-only patient is called Patient', () {
      final rows = mergePatients([], [
        appt('a', DateTime(2027, 1, 3), patientId: 'u3', patient: ''),
      ]);
      expect(rows.single.name, 'Patient');
    });

    test('newest session first, then by name', () {
      final rows = mergePatients(
        [grant('g', 'Zed'), grant('h', 'Adam')],
        [
          appt('a', DateTime(2027, 1, 3), patientId: 'u1', patient: 'Old'),
          appt('b', DateTime(2027, 1, 9), patientId: 'u2', patient: 'New'),
        ],
      );
      expect(rows.map((r) => r.name), ['New', 'Old', 'Adam', 'Zed']);
    });
  });

  Future<void> pump(
    WidgetTester tester, {
    List<JournalGrant> grants = const [],
    List items = const [],
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PatientsTab(
          me: me,
          journal: FakePracticeJournal(me, grants: grants),
          appointments: FakeAppointments([...items]),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('search filters the rows', (tester) async {
    await pump(
      tester,
      grants: [grant('u1', 'Amina'), grant('u2', 'Bilal')],
    );
    expect(find.text('Amina'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('patient_search')), 'bil');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Amina'), findsNothing);
    expect(find.text('Bilal'), findsOneWidget);
  });

  testWidgets('a row without a journal does not open the journal', (
    tester,
  ) async {
    await pump(
      tester,
      items: [appt('a', DateTime(2027, 1, 3), patientId: 'u2', patient: 'Bilal')],
    );
    await tester.tap(find.text('Bilal'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SymptomJournalScreen), findsNothing);
  });

  testWidgets('an empty list says there are no patients', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester);
    expect(find.text('No patients yet'), findsOneWidget);
  });

  testWidgets('typing in search does not ask for the share code again', (
    tester,
  ) async {
    final journal = _CountingJournal(me, grants: [grant('u1', 'Amina')]);
    await tester.pumpWidget(
      MaterialApp(
        home: PatientsTab(
          me: me,
          journal: journal,
          appointments: FakeAppointments([]),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    for (final q in ['a', 'am', 'ami']) {
      await tester.enterText(find.byKey(const Key('patient_search')), q);
      await tester.pump();
    }
    expect(journal.codeCalls, 1);
  });
}
