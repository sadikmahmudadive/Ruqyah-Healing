import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/practitioner/session_notes_screen.dart';
import 'package:ruqyahhealing/screens/tabs/bookings_tab.dart';
import 'package:ruqyahhealing/services/practitioner_appointments.dart';

import 'support/fake_practitioner.dart';

final _when = DateTime(2027, 1, 6, 10);

Future<(FakeAppointments, ValueNotifier<bool?>)> _open(
  WidgetTester tester, {
  String type = 'Ruqyah_Physical',
  FakeAppointments? repo,
}) async {
  final a = appt('a1', _when, status: 'confirmed', type: type);
  final fake = repo ?? FakeAppointments([a]);
  final popped = ValueNotifier<bool?>(null);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              popped.value = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) =>
                      SessionNotesScreen(appointment: a, repository: fake),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return (fake, popped);
}

void main() {
  testWidgets('a Hijama session asks for points treated', (tester) async {
    await _open(tester, type: 'Hijama_Wet');
    expect(find.byKey(const Key('notes_points')), findsOneWidget);
  });

  testWidgets('a Ruqyah session does not', (tester) async {
    await _open(tester);
    expect(find.byKey(const Key('notes_points')), findsNothing);
  });

  testWidgets('1001 characters blocks saving', (tester) async {
    final (fake, _) = await _open(tester);
    await tester.enterText(
      find.byKey(const Key('notes_happened')),
      'x' * 1001,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('save_notes')));
    await tester.pumpAndSettle();
    expect(fake.completedLogs, isEmpty);
    expect(find.byType(SessionNotesScreen), findsOneWidget);
  });

  testWidgets('a valid save completes once with trimmed text and points', (
    tester,
  ) async {
    final (fake, popped) = await _open(tester, type: 'Hijama_Wet');
    await tester.enterText(
      find.byKey(const Key('notes_happened')),
      '  Calm session  ',
    );
    await tester.enterText(
      find.byKey(const Key('notes_recommendations')),
      ' Drink water ',
    );
    await tester.enterText(find.byKey(const Key('notes_points')), 'A, B');
    await tester.tap(find.byKey(const Key('save_notes')));
    await tester.pumpAndSettle();
    final log = fake.completedLogs['a1']!;
    expect(log.pointsTreated, ['A', 'B']);
    expect(log.patientReaction, 'Calm session');
    expect(log.practitionerRecommendations, 'Drink water');
    expect(popped.value, true);
  });

  testWidgets('two quick taps on Save make one call', (tester) async {
    final (fake, _) = await _open(tester);
    await tester.tap(find.byKey(const Key('save_notes')));
    await tester.tap(find.byKey(const Key('save_notes')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(fake.completedLogs, hasLength(1));
  });

  testWidgets('a failed save stays open and says so', (tester) async {
    final repo = FakeAppointments([])..completeError = StateError('nope');
    await _open(tester, repo: repo);
    await tester.tap(find.byKey(const Key('save_notes')));
    await tester.pumpAndSettle();
    expect(find.byType(SessionNotesScreen), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  group('SessionRecommendations', () {
    testWidgets('shows the text when present', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: SessionRecommendations('Drink water')),
      );
      expect(find.text('Drink water'), findsOneWidget);
    });

    testWidgets('shows nothing when empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: SessionRecommendations('')),
      );
      expect(find.byType(Text), findsNothing);
    });
  });

  test('a confirmed session that has passed is waiting to be closed', () {
    final view = buildTodayView([
      appt('old', DateTime(2027, 1, 5, 9), status: 'confirmed'),
      appt('older', DateTime(2027, 1, 4, 9), status: 'confirmed'),
      appt('soon', DateTime(2027, 1, 6, 11), status: 'confirmed'),
    ], DateTime(2027, 1, 6, 10));
    expect(view.toClose.map((a) => a.appointmentId), ['older', 'old']);
    expect(view.next?.appointmentId, 'soon');
  });
}
