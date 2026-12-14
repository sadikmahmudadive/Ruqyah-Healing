import 'package:flutter/foundation.dart';

/// One Firestore document reduced to its id and data, so parsing can be unit
/// tested without Firebase.
typedef RawDoc = ({String id, Map<String, dynamic> data});

/// Parses every document with [parse], skipping (and logging) any document
/// that throws, so one malformed document never takes down a whole snapshot.
/// If every document is bad the result is empty, which callers treat like an
/// empty collection.
List<T> parseDocs<T>(
  Iterable<RawDoc> docs,
  T Function(Map<String, dynamic> data, String id) parse, {
  String label = 'docs',
}) {
  final out = <T>[];
  for (final doc in docs) {
    try {
      out.add(parse(doc.data, doc.id));
    } catch (e) {
      debugPrint('parseDocs($label): skipping malformed doc ${doc.id}: $e');
    }
  }
  return out;
}
