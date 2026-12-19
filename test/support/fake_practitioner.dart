import 'dart:async';

import 'package:ruqyahhealing/models/appointment_model.dart';
import 'package:ruqyahhealing/services/booking_service.dart';
import 'package:ruqyahhealing/services/practitioner_appointments.dart';
import 'package:ruqyahhealing/models/therapist_model.dart';
import 'package:ruqyahhealing/services/practitioner_listing.dart';
import 'package:ruqyahhealing/services/symptom_journal.dart';

TherapistModel listingModel({
  String id = 'p1',
  String name = 'Ustadh Karim',
  String status = 'pending',
  List<String> specialties = const ['Ruqyah'],
  Map<String, List<String>> hours = const {
    'Mon': ['9:00 AM'],
  },
  int fee = 1200,
  String practitionerType = '',
}) => TherapistModel(
  therapistId: id,
  practitionerType: practitionerType,
  name: name,
  profileImageUrl: '',
  specialties: specialties,
  experienceYears: 5,
  verifiedStatus: status,
  rating: 0,
  totalReviews: 0,
  location: const TherapistLocation(
    city: 'Dhaka',
    chamberAddress: 'Road 5',
    latitude: 23.8,
    longitude: 90.4,
  ),
  scheduling: TherapistScheduling(weeklyHours: hours, bookedSlots: const []),
  pricePerSession: fee.toDouble(),
  createdAt: DateTime(2026),
);

/// In-memory listings. Streams emit the current value on listen and again
/// after every change.
class FakeListings implements ListingRepository {
  FakeListings({this.mine, List<TherapistModel> approvedOnes = const []})
    : others = [...approvedOnes];

  TherapistModel? mine;
  final List<TherapistModel> others;
  final created = <ListingDraft>[];
  final updated = <ListingDraft>[];
  final savedHours = <Map<String, List<String>>>[];
  bool approvedFails = false;
  final _changes = StreamController<void>.broadcast();

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  @override
  Stream<TherapistModel?> watch(String uid) => _live(() => mine);

  @override
  Future<void> create(String uid, ListingDraft d) async {
    created.add(d);
  }

  @override
  Future<void> update(String uid, ListingDraft d) async {
    updated.add(d);
  }

  @override
  Future<void> saveHours(String uid, Map<String, List<String>> hours) async {
    savedHours.add(hours);
  }

  @override
  Stream<List<TherapistModel>> approved() {
    if (approvedFails) return Stream.error(Exception('offline'));
    return _live(
      () => others.where((m) => m.verifiedStatus != 'pending').toList(),
    );
  }
}

/// A journal repository for the practitioner screens: a fixed identity, a
/// fixed share code and a list of patients who shared.
class FakePracticeJournal implements JournalRepository {
  FakePracticeJournal(this.user, {this.grants = const []});

  final JournalUser? user;
  final List<JournalGrant> grants;

  @override
  Future<JournalUser?> me() async => user;
  @override
  Future<String> shareCode(JournalUser practitioner) async => 'ABCD2345';
  @override
  Stream<List<JournalGrant>> grantedTo(String practitionerUid) =>
      Stream.value(grants);

  @override
  Stream<List<JournalEntry>> entries(String patientUid) => Stream.value([]);
  @override
  Future<void> addEntry(String p, String text, JournalUser a) async {}
  @override
  Future<void> editEntry(String p, String id, String text, JournalUser e) async {}
  @override
  Future<void> deleteEntry(String p, String id) async {}
  @override
  Future<JournalUser?> findByCode(String code) async => null;
  @override
  Future<void> grant(JournalUser p, JournalUser d) async {}
  @override
  Future<void> revoke(String p, String d) async {}
  @override
  Stream<List<JournalGrant>> grantedBy(String uid) => Stream.value([]);
}

AppointmentModel appt(
  String id,
  DateTime time, {
  String status = 'pending',
  String patient = 'Amina',
  String patientId = 'pt1',
  String type = 'Ruqyah_Physical',
}) => AppointmentModel(
  appointmentId: id,
  patientId: patientId,
  therapistId: 'p1',
  therapyType: type,
  scheduledTime: time,
  status: status,
  paymentId: '',
  createdAt: time,
  patientName: patient,
);

/// In-memory appointments for one practitioner. `respond` follows the real
/// rule: only a request can be answered; anything else returns false.
class FakeAppointments implements PractitionerAppointments {
  FakeAppointments(List<AppointmentModel> items) : _items = [...items];

  final List<AppointmentModel> _items;
  final answered = <String>[];
  final completedLogs = <String, SessionLog>{};
  final _changes = StreamController<void>.broadcast();

  /// Forces `respond` to report a changed request even when the list shows it
  /// as pending (the list can be a moment behind the server).
  bool? forcedRespondResult;
  Object? completeError;

  @override
  Stream<List<AppointmentModel>> forPractitioner(String uid) async* {
    yield [..._items];
    await for (final _ in _changes.stream) {
      yield [..._items];
    }
  }

  void _set(String id, String status) {
    final i = _items.indexWhere((a) => a.appointmentId == id);
    final a = _items[i];
    _items[i] = AppointmentModel(
      appointmentId: a.appointmentId,
      patientId: a.patientId,
      therapistId: a.therapistId,
      therapyType: a.therapyType,
      scheduledTime: a.scheduledTime,
      status: status,
      paymentId: a.paymentId,
      createdAt: a.createdAt,
      patientName: a.patientName,
      sessionLog: a.sessionLog,
    );
    _changes.add(null);
  }

  @override
  Future<bool> respond(String id, {required bool accept}) async {
    answered.add('$id ${accept ? 'accept' : 'decline'}');
    final i = _items.indexWhere((a) => a.appointmentId == id);
    final ok = forcedRespondResult ?? (i >= 0 && isRequest(_items[i]));
    if (ok) _set(id, accept ? 'confirmed' : 'cancelled');
    return ok;
  }

  @override
  Future<void> complete(String id, SessionLog log) async {
    if (completeError != null) throw completeError!;
    completedLogs[id] = log;
    _set(id, 'completed');
  }
}
