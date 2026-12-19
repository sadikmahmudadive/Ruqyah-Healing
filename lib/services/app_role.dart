import 'package:flutter/foundation.dart';

import 'firebase_service.dart';

/// Emits the signed-in person's role. Faked in tests.
typedef RoleStream = Stream<String> Function();

/// The role stored on the signed-in user's profile; `patient` when nobody is
/// signed in or Firebase is not available.
Stream<String> defaultRoleStream() {
  try {
    final user = FirebaseService.currentUser;
    if (user == null) return Stream.value('patient');
    return FirebaseService.getUserProfileStream(
      user.uid,
    ).map((profile) => profile?.role ?? 'patient');
  } catch (_) {
    return Stream.value('patient');
  }
}

/// A practitioner who chose to use the app as a patient. Lasts for the
/// session only, and is ignored for everyone who is not a practitioner.
final ValueNotifier<bool> viewAsPatient = ValueNotifier<bool>(false);
