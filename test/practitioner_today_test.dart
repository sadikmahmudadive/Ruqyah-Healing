import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/practitioner/today_tab.dart';
import 'package:ruqyahhealing/services/practitioner_appointments.dart';
import 'package:ruqyahhealing/services/symptom_journal.dart';

import 'support/fake_practitioner.dart';

// Wednesday 6 January 2027, 10:00. The week runs Monday 4th to Sunday 10th.
final now = DateTime(2027, 1, 6, 10);
const me = JournalUser(uid: 'p1', name: 'Ustadh Karim', role: 'raki');

void main() {
  group('buildTodayView', () {
    test('sorts appointments into their sections', () {
      final view = buildTodayView([
        appt('req2', DateTime(2027, 1, 8, 9)),
        appt('req1', DateTime(2027, 1, 7, 9)),
        appt('pastReq', DateTime(2027, 1, 5, 9)),
        appt('next', DateTime(2027, 1, 6, 11), status: 'confirmed'),
        appt('later', DateTime(2027, 1, 6, 15), status: 'confirmed'),
        appt('tomorrow', DateTime(2027, 1, 7, 15), status: 'confirmed'),
        appt('done1', DateTime(2027, 1, 4, 9), status: 'completed'),
        appt('done2', DateTime(2027, 1, 5, 9), status: 'completed'),
        appt('gone', DateTime(2027, 1, 6, 12), status: 'cancelled'),
      ], now);
      expect(view.requests.map((a) => a.appointmentId), ['req1', 'req2']);
      expect(view.next?.appointmentId, 'next');
      expect(view.laterToday.map((a) => a.appointmentId), ['later']);
      expect(view.recent.map((a) => a.appointmentId), ['done2', 'done1']);
      expect(view.completed, 2);
      expect(view.today, 2); // next and later; the cancelled one is not counted
    });

    test('the week runs Monday to Sunday', () {
      final view = buildTodayView([
        appt('sunLate', DateTime(2027, 1, 10, 23, 30), status: 'confirmed'),
        appt('monEarly', DateTime(2027, 1, 11, 0, 30), status: 'confirmed'),
        appt('monStart', DateTime(2027, 1, 4, 0, 5), status: 'completed'),
        appt('lastSun', DateTime(2027, 1, 3, 23, 30), status: 'completed'),
      ], now);
      expect(view.thisWeek, 2); // sunLate and monStart
    });

    test('an empty list gives an empty view', () {
      final view = buildTodayView([], now);
      expect(view.requests, isEmpty);
      expect(view.next, isNull);
      expect((view.today, view.thisWeek, view.completed), (0, 0, 0));
    });

    test('keeps at most five recent sessions', () {
      final view = buildTodayView([
        for (var i = 0; i < 8; i++)
          appt('d$i', DateTime(2026, 12, 1 + i, 9), status: 'completed'),
      ], now);
      expect(view.recent, hasLength(5));
      expect(view.completed, 8);
    });
  });

  group('Today tab', () {
    Future<void> open(
      WidgetTester tester, {
      required FakeListings listings,
      required FakeAppointments appointments,
    }) async {
      tester.view.physicalSize = const Size(900, 3200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TodayTab(
              me: me,
              listings: listings,
              appointments: appointments,
              clock: () => now,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('with no listing it offers setup and shows no sessions', (
      tester,
    ) async {
      await open(
        tester,
        listings: FakeListings(),
        appointments: FakeAppointments([appt('r', DateTime(2027, 1, 7, 9))]),
      );
      expect(find.text('Set up your listing'), findsOneWidget);
      expect(find.text('Requests'), findsNothing);
    });

    testWidgets('a request names the patient, or Patient when unknown', (
      tester,
    ) async {
      await open(
        tester,
        listings: FakeListings(mine: listingModel(status: 'verified_basic')),
        appointments: FakeAppointments([
          appt('r1', DateTime(2027, 1, 7, 9), patient: 'Amina'),
          appt('r2', DateTime(2027, 1, 7, 11), patient: ''),
        ]),
      );
      expect(find.text('Requests'), findsOneWidget);
      expect(find.text('Amina'), findsOneWidget);
      expect(find.text('Patient'), findsOneWidget);
    });

    testWidgets('Accept confirms the request and moves it to Next session', (
      tester,
    ) async {
      final appointments = FakeAppointments([
        appt('r1', DateTime(2027, 1, 7, 9)),
      ]);
      await open(
        tester,
        listings: FakeListings(mine: listingModel(status: 'verified_basic')),
        appointments: appointments,
      );
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(appointments.answered, ['r1 accept']);
      expect(find.text('Accept'), findsNothing);
      expect(find.text('Next session'), findsOneWidget);
    });

    testWidgets('Decline sends a decline', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
      final appointments = FakeAppointments([
        appt('r1', DateTime(2027, 1, 7, 9)),
      ]);
      await open(
        tester,
        listings: FakeListings(mine: listingModel(status: 'verified_basic')),
        appointments: appointments,
      );
      await tester.tap(find.text('Decline'));
      await tester.pump(const Duration(seconds: 1));
      expect(appointments.answered, ['r1 decline']);
    });

    testWidgets(
      'a request the patient already cancelled is not brought back and the '
      'practitioner is told',
      (tester) async {
        final appointments = FakeAppointments([
          appt('r1', DateTime(2027, 1, 7, 9)),
        ])..forcedRespondResult = false;
        await open(
          tester,
          listings: FakeListings(mine: listingModel(status: 'verified_basic')),
          appointments: appointments,
        );
        await tester.tap(find.text('Accept'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('This request has changed.'), findsOneWidget);
        expect(find.text('Next session'), findsNothing);
      },
    );
  });
}
