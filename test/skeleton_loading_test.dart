import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/appointment_model.dart';
import 'package:ruqyahhealing/models/therapist_model.dart';
import 'package:ruqyahhealing/screens/patient_journals_screen.dart';
import 'package:ruqyahhealing/screens/practitioner/patients_tab.dart';
import 'package:ruqyahhealing/screens/practitioner/schedule_tab.dart';
import 'package:ruqyahhealing/screens/practitioner/today_tab.dart';
import 'package:ruqyahhealing/services/symptom_journal.dart';
import 'package:ruqyahhealing/widgets/skeletons.dart';

import 'support/fake_practitioner.dart';

const me = JournalUser(uid: 'p1', name: 'Ustadh Karim', role: 'raki');

// Fakes whose data never arrives.
class _SlowListings extends FakeListings {
  @override
  Stream<TherapistModel?> watch(String uid) =>
      StreamController<TherapistModel?>().stream;
}

class _SlowAppointments extends FakeAppointments {
  _SlowAppointments() : super([]);
  @override
  Stream<List<AppointmentModel>> forPractitioner(String uid) =>
      StreamController<List<AppointmentModel>>().stream;
}

class _SlowJournal extends FakePracticeJournal {
  _SlowJournal() : super(me);
  @override
  Stream<List<JournalGrant>> grantedTo(String uid) =>
      StreamController<List<JournalGrant>>().stream;
}

Future<void> _show(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(MaterialApp(home: home));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('Today shows a skeleton, not the setup card, while loading', (
    tester,
  ) async {
    await _show(
      tester,
      TodayTab(
        me: me,
        listings: _SlowListings(),
        appointments: _SlowAppointments(),
      ),
    );
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.text('Set up your listing'), findsNothing);
  });

  testWidgets('Today waits for appointments before saying there are none', (
    tester,
  ) async {
    await _show(
      tester,
      TodayTab(
        me: me,
        listings: FakeListings(mine: listingModel()),
        appointments: _SlowAppointments(),
      ),
    );
    expect(find.byType(SkeletonList), findsOneWidget);
  });

  testWidgets('Schedule shows a skeleton while loading', (tester) async {
    await _show(
      tester,
      ScheduleTab(
        me: me,
        listings: _SlowListings(),
        appointments: _SlowAppointments(),
      ),
    );
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.text('Set up your listing'), findsNothing);
  });

  testWidgets('Patients shows a skeleton, not "no patients", while loading', (
    tester,
  ) async {
    await _show(
      tester,
      PatientsTab(
        me: me,
        journal: _SlowJournal(),
        appointments: _SlowAppointments(),
      ),
    );
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.text('No patients yet'), findsNothing);
  });

  testWidgets('shared journals show a skeleton while loading', (tester) async {
    await _show(tester, PatientJournalsScreen(repository: _SlowJournal()));
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.text('No patient has shared yet.'), findsNothing);
  });
}
