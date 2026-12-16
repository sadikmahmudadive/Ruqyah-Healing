import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_service.dart';

/// Account types a patient can share the journal with. Keep in step with the
/// sign-up screen and firestore.rules.
const kPractitionerRoles = {
  'raki',
  'therapist',
  'doctor',
  'hakim',
  'physiotherapist',
  'psychiatrist',
};

const kJournalMaxLength = 2000;

String roleLabel(String role) => role == 'patient' || role.isEmpty
    ? 'Patient'
    : role[0].toUpperCase() + role.substring(1);

/// A signed-in person, or a practitioner found by their share code.
class JournalUser {
  final String uid;
  final String name;
  final String role;

  const JournalUser({
    required this.uid,
    required this.name,
    required this.role,
  });

  bool get isPractitioner => kPractitionerRoles.contains(role);
}

class JournalEntry {
  final String id;
  final String text;
  final String authorName;
  final String authorRole;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String updatedByName;

  const JournalEntry({
    required this.id,
    required this.text,
    required this.authorName,
    required this.authorRole,
    required this.createdAt,
    required this.updatedAt,
    required this.updatedByName,
  });

  bool get edited => updatedAt.isAfter(createdAt);
}

/// A patient's permission for one practitioner to open their journal.
class JournalGrant {
  final String patientUid;
  final String patientName;
  final String practitionerUid;
  final String practitionerName;
  final String practitionerRole;

  const JournalGrant({
    required this.patientUid,
    required this.patientName,
    required this.practitionerUid,
    required this.practitionerName,
    required this.practitionerRole,
  });
}

/// The symptom journal: part of the patient's medical record, stored under
/// `users/{patientUid}/journal` and shared only with practitioners the
/// patient has added.
abstract class JournalRepository {
  /// Null when nobody is signed in.
  Future<JournalUser?> me();

  /// Newest first.
  Stream<List<JournalEntry>> entries(String patientUid);

  Future<void> addEntry(String patientUid, String text, JournalUser author);

  Future<void> editEntry(
    String patientUid,
    String entryId,
    String text,
    JournalUser editor,
  );

  Future<void> deleteEntry(String patientUid, String entryId);

  /// The practitioner's own code, created the first time it is asked for.
  Future<String> shareCode(JournalUser practitioner);

  Future<JournalUser?> findByCode(String code);

  Future<void> grant(JournalUser patient, JournalUser practitioner);

  Future<void> revoke(String patientUid, String practitionerUid);

  Stream<List<JournalGrant>> grantedBy(String patientUid);

  Stream<List<JournalGrant>> grantedTo(String practitionerUid);
}

class FirestoreJournalRepository implements JournalRepository {
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _journal(String patientUid) =>
      _db.collection('users').doc(patientUid).collection('journal');

  @override
  Future<JournalUser?> me() async {
    final user = FirebaseService.currentUser;
    if (user == null) return null;
    final profile = await FirebaseService.getUserProfile(user.uid);
    var name = profile?.name ?? '';
    if (name.isEmpty) name = user.displayName ?? '';
    if (name.isEmpty) name = user.email ?? user.phoneNumber ?? 'User';
    return JournalUser(
      uid: user.uid,
      name: name,
      role: profile?.role ?? 'patient',
    );
  }

  @override
  Stream<List<JournalEntry>> entries(String patientUid) {
    return _journal(patientUid)
        .orderBy('created_at', descending: true)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs) _entry(doc.id, doc.data()),
          ],
        );
  }

  static JournalEntry _entry(String id, Map<String, dynamic> data) {
    final created =
        DateTime.tryParse('${data['created_at']}') ?? DateTime(1970);
    return JournalEntry(
      id: id,
      text: '${data['text'] ?? ''}',
      authorName: '${data['author_name'] ?? ''}',
      authorRole: '${data['author_role'] ?? 'patient'}',
      createdAt: created,
      updatedAt: DateTime.tryParse('${data['updated_at']}') ?? created,
      updatedByName: '${data['updated_by_name'] ?? ''}',
    );
  }

  @override
  Future<void> addEntry(String patientUid, String text, JournalUser author) {
    final now = DateTime.now().toUtc().toIso8601String();
    return _journal(patientUid).add({
      'text': text,
      'author_uid': author.uid,
      'author_name': author.name,
      'author_role': author.role,
      'created_at': now,
      'updated_at': now,
      'updated_by': author.uid,
      'updated_by_name': author.name,
    });
  }

  @override
  Future<void> editEntry(
    String patientUid,
    String entryId,
    String text,
    JournalUser editor,
  ) {
    return _journal(patientUid).doc(entryId).update({
      'text': text,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      'updated_by': editor.uid,
      'updated_by_name': editor.name,
    });
  }

  @override
  Future<void> deleteEntry(String patientUid, String entryId) =>
      _journal(patientUid).doc(entryId).delete();

  @override
  Future<String> shareCode(JournalUser practitioner) async {
    final profile = _db.collection('users').doc(practitioner.uid);
    final existing = (await profile.get()).data()?['share_code'];
    if (existing is String && existing.isNotEmpty) return existing;

    // No 0/O or 1/I/L, so the code survives being read aloud.
    const alphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
    final random = Random.secure();
    final code = List.generate(
      8,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
    final batch = _db.batch()
      ..set(_db.collection('doctor_codes').doc(code), {
        'uid': practitioner.uid,
        'name': practitioner.name,
        'role': practitioner.role,
      })
      ..set(profile, {'share_code': code}, SetOptions(merge: true));
    await batch.commit();
    return code;
  }

  @override
  Future<JournalUser?> findByCode(String code) async {
    final data = (await _db.collection('doctor_codes').doc(code).get()).data();
    if (data == null) return null;
    return JournalUser(
      uid: '${data['uid']}',
      name: '${data['name']}',
      role: '${data['role']}',
    );
  }

  @override
  Future<void> grant(JournalUser patient, JournalUser practitioner) {
    return _db
        .collection('journal_access')
        .doc('${patient.uid}_${practitioner.uid}')
        .set({
          'patient_uid': patient.uid,
          'patient_name': patient.name,
          'practitioner_uid': practitioner.uid,
          'practitioner_name': practitioner.name,
          'practitioner_role': practitioner.role,
          'granted_at': DateTime.now().toUtc().toIso8601String(),
        });
  }

  @override
  Future<void> revoke(String patientUid, String practitionerUid) => _db
      .collection('journal_access')
      .doc('${patientUid}_$practitionerUid')
      .delete();

  @override
  Stream<List<JournalGrant>> grantedBy(String patientUid) =>
      _grants('patient_uid', patientUid);

  @override
  Stream<List<JournalGrant>> grantedTo(String practitionerUid) =>
      _grants('practitioner_uid', practitionerUid);

  Stream<List<JournalGrant>> _grants(String field, String uid) {
    return _db
        .collection('journal_access')
        .where(field, isEqualTo: uid)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              JournalGrant(
                patientUid: '${doc.data()['patient_uid']}',
                patientName: '${doc.data()['patient_name']}',
                practitionerUid: '${doc.data()['practitioner_uid']}',
                practitionerName: '${doc.data()['practitioner_name']}',
                practitionerRole: '${doc.data()['practitioner_role']}',
              ),
          ],
        );
  }
}
