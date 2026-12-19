import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/appointment_model.dart';
import 'package:ruqyahhealing/screens/booking_confirmation_screen.dart';
import 'package:ruqyahhealing/services/booking_service.dart';

class FakeBookings implements BookingRepository {
  FakeBookings({this.signedIn = true, this.fails = false});

  final bool signedIn;
  final bool fails;
  final saved = <AppointmentModel>[];

  @override
  ({String uid, String name})? get user =>
      signedIn ? (uid: 'p1', name: 'Amina') : null;
  @override
  String newId() => 'a1';
  @override
  Future<void> save(AppointmentModel appointment) async {
    if (fails) throw Exception('denied');
    saved.add(appointment);
  }

  @override
  Future<void> cancel(String appointmentId) async {}
}

AppointmentModel at(String id, DateTime time, [String status = 'pending']) =>
    AppointmentModel(
      appointmentId: id,
      patientId: 'p1',
      therapistId: '',
      therapyType: 'Ruqyah_Physical',
      scheduledTime: time,
      status: status,
      paymentId: '',
      createdAt: time,
    );

extension on AppointmentModel {
  AppointmentModel copyNamed(String name) => AppointmentModel(
    appointmentId: appointmentId,
    patientId: patientId,
    therapistId: therapistId,
    therapyType: therapyType,
    scheduledTime: scheduledTime,
    status: status,
    paymentId: paymentId,
    createdAt: createdAt,
    patientName: name,
  );
}

void main() {
  Future<void> confirm(WidgetTester tester, FakeBookings repo) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BookingConfirmationScreen(
          repository: repo,
          therapistId: 'ther_4',
          therapyType: 'Hijama_Physical',
          scheduledTime: DateTime(2027, 1, 5, 15),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Confirm Booking ৳1260'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Booking ৳1260'));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('confirming saves a pending appointment', (tester) async {
    final repo = FakeBookings();
    await confirm(tester, repo);
    expect(find.text('Booking request saved'), findsOneWidget);
    final a = repo.saved.single;
    expect(
      (a.patientId, a.therapistId, a.therapistName, a.therapyType),
      ('p1', 'ther_4', 'Dr. Salma Rahman', 'Hijama_Physical'),
    );
    expect((a.status, a.fee), ('pending', 1260));
    final restored = AppointmentModel.fromMap(a.toFirestore(), 'a1');
    expect(restored.scheduledTime, DateTime(2027, 1, 5, 15));
    expect(restored.therapistName, 'Dr. Salma Rahman');
  });

  testWidgets('the booking carries the patient name for the practitioner', (
    tester,
  ) async {
    final repo = FakeBookings();
    await confirm(tester, repo);
    final a = repo.saved.single;
    expect(a.patientName, 'Amina');
    expect(AppointmentModel.fromMap(a.toFirestore(), 'a1').patientName, 'Amina');
  });

  test('an appointment saved before names were stored reads as Patient', () {
    final old = AppointmentModel.fromMap({'patient_id': 'p1'}, 'x');
    expect(old.patientName, '');
    expect(patientLabel(old), 'Patient');
    expect(patientLabel(at('n', DateTime(2027)).copyNamed('Noor')), 'Noor');
  });

  test('only pending requests count as requests', () {
    for (final s in ['pending', 'pending_payment']) {
      expect(isRequest(at('a', DateTime(2027), s)), isTrue, reason: s);
    }
    for (final s in ['confirmed', 'completed', 'cancelled', 'canceled']) {
      expect(isRequest(at('a', DateTime(2027), s)), isFalse, reason: s);
    }
  });

  for (final (name, repo) in [
    ('a guest', FakeBookings(signedIn: false)),
    ('a failed save', FakeBookings(fails: true)),
  ]) {
    testWidgets('$name is not told it worked', (tester) async {
      await confirm(tester, repo);
      expect(find.text('Booking request saved'), findsNothing);
      expect(repo.saved, isEmpty);
      await tester.pump(const Duration(seconds: 10)); // let the toast leave
      await tester.pumpAndSettle();
    });
  }

  test('next appointment is the soonest open one still ahead', () {
    final now = DateTime(2027, 1, 1);
    final next = nextAppointment([
      at('later', DateTime(2027, 2, 1)),
      at('past', DateTime(2026, 12, 1)),
      at('cancelled', DateTime(2027, 1, 2), 'cancelled'),
      at('soon', DateTime(2027, 1, 3)),
    ], now);
    expect(next?.appointmentId, 'soon');
    expect(nextAppointment([], now), isNull);
  });

  test('slot and therapy type', () {
    final day = DateTime(2027, 1, 1);
    expect(slotTime(day, '12:30 PM'), DateTime(2027, 1, 1, 12, 30));
    expect(slotTime(day, '9:00 AM'), DateTime(2027, 1, 1, 9));
    expect(
      therapyTypeFor('Online Ruqyah Video Session', online: true),
      'Ruqyah_Online',
    );
    expect(
      therapyTypeFor('Hijama Therapy (In-person)', online: false),
      'Hijama_Physical',
    );
  });
}
