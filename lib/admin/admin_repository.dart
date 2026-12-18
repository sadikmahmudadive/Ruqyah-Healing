import 'package:cloud_firestore/cloud_firestore.dart';

/// One document: its id and its fields.
class AdminDoc {
  const AdminDoc(this.id, this.data);

  final String id;
  final Map<String, dynamic> data;
}

/// What the admin screens need from the database. A seam so tests need no
/// Firebase; production talks to Firestore, where the security rules let only
/// `admin: true` accounts through.
abstract class AdminRepository {
  Future<int> count(String collection);

  /// Up to [limit] documents, unordered.
  Future<List<AdminDoc>> list(String collection, {int limit = 300});

  /// Changes only the fields in [data].
  Future<void> update(String collection, String id, Map<String, dynamic> data);

  Future<String> create(String collection, Map<String, dynamic> data);

  Future<void> delete(String collection, String id);
}

class FirestoreAdminRepository implements AdminRepository {
  FirestoreAdminRepository([FirebaseFirestore? db]) : _db = db;

  FirebaseFirestore? _db;
  FirebaseFirestore get _firestore => _db ??= FirebaseFirestore.instance;

  @override
  Future<int> count(String collection) async {
    final snap = await _firestore.collection(collection).count().get();
    return snap.count ?? 0;
  }

  @override
  Future<List<AdminDoc>> list(String collection, {int limit = 300}) async {
    final snap = await _firestore.collection(collection).limit(limit).get();
    return [for (final d in snap.docs) AdminDoc(d.id, _plain(d.data()))];
  }

  @override
  Future<void> update(
    String collection,
    String id,
    Map<String, dynamic> data,
  ) => _firestore.collection(collection).doc(id).update(data);

  @override
  Future<String> create(String collection, Map<String, dynamic> data) async {
    final ref = await _firestore.collection(collection).add(data);
    return ref.id;
  }

  @override
  Future<void> delete(String collection, String id) =>
      _firestore.collection(collection).doc(id).delete();

  /// Timestamps become ISO strings, so every value is plain data.
  static Map<String, dynamic> _plain(Map<String, dynamic> data) => {
    for (final e in data.entries) e.key: _convert(e.value),
  };

  static dynamic _convert(dynamic v) {
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is List) return v.map(_convert).toList();
    if (v is Map) {
      return {for (final e in v.entries) '${e.key}': _convert(e.value)};
    }
    return v;
  }
}
