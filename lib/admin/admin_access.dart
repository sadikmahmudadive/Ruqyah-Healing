import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Whether the signed-in account is an admin.
///
/// Admin is the Firebase custom claim `admin: true` (set with the script in
/// admin/api, never from the app). The Firestore rules check the same claim,
/// so hiding the admin screens here is a convenience; the database is what
/// actually refuses a non-admin.
class AdminAccess {
  const AdminAccess._();

  /// Replaceable so tests need no Firebase.
  @visibleForTesting
  static Future<bool> Function() check = _fromToken;

  static Future<bool> isAdmin() => check();

  static Future<bool> _fromToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return false;
      // Forces a fresh token, so a claim granted a moment ago is seen without
      // signing out and in.
      final token = await user.getIdTokenResult(true);
      return token.claims?['admin'] == true;
    } catch (e) {
      debugPrint('AdminAccess could not read the claim: $e');
      return false;
    }
  }
}
