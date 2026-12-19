import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/appointment_model.dart';
import 'booking_service.dart';

/// A practitioner's side of the bookings made with them. Faked in tests.
abstract class PractitionerAppointments {
  /// Every appointment booked with this practitioner, in no set order.
  Stream<List<AppointmentModel>> forPractitioner(String uid);

  /// Accepts (`confirmed`) or declines (`cancelled`) a request. Returns false,
  /// writing nothing, when it is no longer a request (the patient cancelled it,
  /// or it was already answered).
  Future<bool> respond(String id, {required bool accept});

  /// Saves the notes and marks a confirmed session `completed`. Throws when
  /// the appointment is not confirmed.
  Future<void> complete(String id, SessionLog log);
}

class FirestoreAppointments implements PractitionerAppointments {
  const FirestoreAppointments();

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('appointments');

  @override
  Stream<List<AppointmentModel>> forPractitioner(String uid) => _col
      .where('therapist_id', isEqualTo: uid)
      .snapshots()
      .map(
        (snap) => [
          for (final doc in snap.docs)
            AppointmentModel.fromMap(doc.data(), doc.id),
        ],
      );

  // Read and write in one transaction, so a request the patient cancelled a
  // moment ago is never turned back into a confirmed one.
  @override
  Future<bool> respond(String id, {required bool accept}) =>
      FirebaseFirestore.instance.runTransaction((tx) async {
        final ref = _col.doc(id);
        final status = (await tx.get(ref)).data()?['status'];
        if (status != kStatusPending && status != 'pending_payment') {
          return false;
        }
        tx.update(ref, {
          'status': accept ? kStatusConfirmed : kStatusCancelled,
        });
        return true;
      });

  @override
  Future<void> complete(String id, SessionLog log) =>
      FirebaseFirestore.instance.runTransaction((tx) async {
        final ref = _col.doc(id);
        final status = (await tx.get(ref)).data()?['status'];
        if (status != kStatusConfirmed) {
          throw StateError('Only a confirmed session can be completed.');
        }
        tx.update(ref, {
          'status': kStatusCompleted,
          'session_log': log.toMap(),
        });
      });
}

/// The appointments sorted into what the Today screen shows.
class TodayView {
  final List<AppointmentModel> requests;
  final AppointmentModel? next;
  final List<AppointmentModel> laterToday;

  /// Confirmed sessions whose time has passed, oldest first: still to be
  /// closed with notes.
  final List<AppointmentModel> toClose;
  final List<AppointmentModel> recent;
  final int today;
  final int thisWeek;
  final int completed;

  const TodayView({
    required this.requests,
    required this.next,
    required this.laterToday,
    required this.toClose,
    required this.recent,
    required this.today,
    required this.thisWeek,
    required this.completed,
  });
}

bool _cancelled(AppointmentModel a) => a.status.startsWith('cancel');

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

TodayView buildTodayView(List<AppointmentModel> all, DateTime now) {
  int byTime(AppointmentModel a, AppointmentModel b) =>
      a.scheduledTime.compareTo(b.scheduledTime);

  final requests = all
      .where((a) => isRequest(a) && !a.scheduledTime.isBefore(now))
      .toList()
    ..sort(byTime);
  final coming = all
      .where((a) => a.status == kStatusConfirmed && !a.scheduledTime.isBefore(now))
      .toList()
    ..sort(byTime);
  final toClose = all
      .where((a) => a.status == kStatusConfirmed && a.scheduledTime.isBefore(now))
      .toList()
    ..sort(byTime);
  final next = coming.firstOrNull;
  final laterToday = coming
      .where((a) => a != next && _sameDay(a.scheduledTime, now))
      .toList();
  final done = all.where((a) => a.status == kStatusCompleted).toList()
    ..sort((a, b) => byTime(b, a));

  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
  final live = all.where((a) => !_cancelled(a));

  return TodayView(
    requests: requests,
    next: next,
    laterToday: laterToday,
    toClose: toClose,
    recent: done.take(5).toList(),
    today: live.where((a) => _sameDay(a.scheduledTime, now)).length,
    thisWeek: live
        .where(
          (a) =>
              !a.scheduledTime.isBefore(monday) &&
              a.scheduledTime.isBefore(nextMonday),
        )
        .length,
    completed: done.length,
  );
}
