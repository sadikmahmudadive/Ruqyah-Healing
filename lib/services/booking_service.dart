import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/appointment_model.dart';
import 'firebase_service.dart';

/// The `status` values the app writes. A patient creates `pending`; the
/// practitioner moves it to `confirmed`, `cancelled` or `completed`.
const kStatusPending = 'pending';
const kStatusConfirmed = 'confirmed';
const kStatusCancelled = 'cancelled';
const kStatusCompleted = 'completed';

/// A booking still waiting for the practitioner to accept or decline it.
bool isRequest(AppointmentModel a) =>
    a.status == kStatusPending || a.status == 'pending_payment';

/// Who booked, for a practitioner's screens.
String patientLabel(AppointmentModel a) =>
    a.patientName.isEmpty ? 'Patient' : a.patientName;

/// Where bookings are saved. Faked in tests.
abstract class BookingRepository {
  /// The signed-in user, or null for a guest.
  ({String uid, String name})? get user;

  String newId();
  Future<void> save(AppointmentModel appointment);
  Future<void> cancel(String appointmentId);
}

class FirestoreBookingRepository implements BookingRepository {
  const FirestoreBookingRepository();

  CollectionReference<Map<String, dynamic>> get _appointments =>
      FirebaseFirestore.instance.collection('appointments');

  @override
  ({String uid, String name})? get user {
    try {
      final user = FirebaseService.currentUser;
      return user == null
          ? null
          : (uid: user.uid, name: user.displayName ?? '');
    } catch (_) {
      return null; // Firebase is not set up
    }
  }

  @override
  String newId() => _appointments.doc().id;

  @override
  Future<void> save(AppointmentModel appointment) =>
      FirebaseService.createAppointment(appointment);

  @override
  Future<void> cancel(String appointmentId) =>
      _appointments.doc(appointmentId).update({'status': kStatusCancelled});
}

/// Whether [slot] looks like "10:30 AM"; anything else cannot be booked.
bool isValidSlot(String slot) =>
    RegExp(r'^(\d+):(\d+) (AM|PM)$').hasMatch(slot);

/// The time to keep selected after changing day: [current] if that day offers
/// it and it is still free, otherwise the first free offered time (or null).
String? keepOrPickSlot(
  String? current,
  List<String> offered,
  bool Function(String) isFree,
) {
  if (current != null && offered.contains(current) && isFree(current)) {
    return current;
  }
  return offered.where(isFree).firstOrNull;
}

/// The moment a slot such as "10:30 AM" falls on [day].
DateTime slotTime(DateTime day, String slot) {
  final match = RegExp(r'^(\d+):(\d+) (AM|PM)$').firstMatch(slot)!;
  return DateTime(
    day.year,
    day.month,
    day.day,
    int.parse(match[1]!) % 12 + (match[3] == 'PM' ? 12 : 0),
    int.parse(match[2]!),
  );
}

/// The stored therapy type, such as "Hijama_Physical" or "Ruqyah_Online".
String therapyTypeFor(String service, {required bool online}) =>
    '${service.contains('Hijama')
        ? 'Hijama'
        : service.contains('Acupuncture')
        ? 'Acupuncture'
        : 'Ruqyah'}_${online ? 'Online' : 'Physical'}';

/// Still to happen, or waiting to be closed: neither done nor cancelled.
bool isOpenAppointment(AppointmentModel a) =>
    !const ['completed', 'cancelled', 'canceled'].contains(a.status);

/// The soonest open appointment that has not started yet.
AppointmentModel? nextAppointment(List<AppointmentModel> all, DateTime now) {
  AppointmentModel? next;
  for (final a in all) {
    if (!isOpenAppointment(a) || a.scheduledTime.isBefore(now)) continue;
    if (next == null || a.scheduledTime.isBefore(next.scheduledTime)) next = a;
  }
  return next;
}
