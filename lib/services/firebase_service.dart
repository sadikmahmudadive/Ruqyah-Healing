import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/daily_ruqyah_guide.dart';
import '../firebase_options.dart';
import '../models/appointment_model.dart';
import '../models/course_model.dart';
import '../models/learn_lesson_model.dart';
import '../models/order_model.dart';
import '../models/therapist_model.dart';
import '../models/wallpaper_model.dart';
import '../models/user_model.dart';
import 'firestore_parse.dart';
import 'notification_center.dart';
import 'push_notification_service.dart';

/// Centralized service handling Firebase Authentication, Firestore NoSQL Database operations,
/// and Firebase Storage connections for the Ruqyah Healing Super-App.
class FirebaseService {
  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Safely initializes Firebase Core with platform options.
  static Future<void> initialize() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 3));
      if (kDebugMode && !kIsWeb) {
        await _auth.setSettings(appVerificationDisabledForTesting: true);
      }
      debugPrint('Firebase initialized successfully');
    } catch (e) {
      debugPrint('Firebase initialization note: $e');
    }

    // Notifications start asynchronously so they never block UI launch. Local
    // setup runs first because it owns the (single) permission prompt.
    unawaited(() async {
      await NotificationCenter.start();
      await PushNotificationService.initialize();
    }());
  }

  // ===========================================================================
  // AUTHENTICATION API
  // ===========================================================================

  static User? get currentUser {
    try {
      return _auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  static Stream<User?> get authStateChanges {
    try {
      return _auth.authStateChanges();
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// Initiates Phone Number OTP Verification.
  static Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required Function(PhoneAuthCredential) onVerificationCompleted,
    required Function(FirebaseAuthException) onVerificationFailed,
    required Function(String verificationId, int? resendToken) onCodeSent,
    required Function(String verificationId) onCodeAutoRetrievalTimeout,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: onVerificationCompleted,
      verificationFailed: onVerificationFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: onCodeAutoRetrievalTimeout,
      timeout: const Duration(seconds: 60),
    );
  }

  /// Signs in using OTP code credential.
  static Future<UserCredential> signInWithOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode,
    );
    return await _auth.signInWithCredential(credential);
  }

  /// Signs in with Google Authentication.
  static Future<UserCredential?> signInWithGoogle() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(
        clientId: kIsWeb || defaultTargetPlatform == TargetPlatform.iOS
            ? '968913433241-rfo96nqtrm1brrbcnmesngcnkcltim1g.apps.googleusercontent.com'
            : null,
      );
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) return null; // User cancelled

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;

      if (user != null) {
        try {
          final fcmToken = await PushNotificationService.getFcmToken() ?? '';
          final existingProfile = await getUserProfile(user.uid);
          if (existingProfile == null) {
            final newUser = UserModel(
              userId: user.uid,
              email: user.email ?? '',
              phone: user.phoneNumber ?? '',
              name: user.displayName ?? 'User',
              role: 'patient',
              fcmToken: fcmToken,
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
              healthProfile: HealthProfile.empty(),
              billing: BillingProfile.empty(),
            );
            await saveUserProfile(newUser);
          } else {
            await updateFcmToken(fcmToken);
          }
        } catch (firestoreError) {
          debugPrint('Firestore profile fetch/save note: $firestoreError');
        }
      }

      return userCredential;
    } catch (e) {
      debugPrint('Error signing in with Google: $e');
      rethrow;
    }
  }

  /// Creates a new user with Email & Password.
  static Future<UserCredential> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    return await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Signs in with Email & Password.
  static Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
  }

  /// Sign Out current user.
  static Future<void> signOut() async {
    await _auth.signOut();
  }

  // ===========================================================================
  // FIRESTORE NO SQL DATABASE OPERATIONS
  // ===========================================================================

  // 1. Users Collection (/users/{user_id})
  static Future<UserModel?> getUserProfile(String userId) async {
    final doc = await _firestore.collection('users').doc(userId).get();
    if (!doc.exists || doc.data() == null) return null;
    return UserModel.fromMap(doc.data()!, doc.id);
  }

  static Future<void> saveUserProfile(UserModel user) async {
    final token = await PushNotificationService.getFcmToken() ?? '';
    final userMap = user.toFirestore();
    if (token.isNotEmpty &&
        (userMap['fcm_token'] == null ||
            (userMap['fcm_token'] as String).isEmpty)) {
      userMap['fcm_token'] = token;
    }
    await _firestore
        .collection('users')
        .doc(user.userId)
        .set(userMap, SetOptions(merge: true));
  }

  /// Updates FCM token in Firestore for current logged-in user.
  static Future<void> updateFcmToken(String? token) async {
    if (token == null || token.isEmpty) return;
    final user = currentUser;
    if (user != null) {
      try {
        await _firestore.collection('users').doc(user.uid).set({
          'fcm_token': token,
          'updated_at': DateTime.now().toIso8601String(),
        }, SetOptions(merge: true));
        debugPrint('FCM token updated in Firestore for user ${user.uid}');
      } catch (e) {
        debugPrint('Error updating FCM token in Firestore: $e');
      }
    }
  }

  static Future<void> updateHealthProfile(
    String userId,
    HealthProfile profile,
  ) async {
    await _firestore.collection('users').doc(userId).update({
      'health_profile': profile.toMap(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  /// Live view of the signed-in user's profile document.
  static Stream<UserModel?> getUserProfileStream(String userId) {
    return _firestore.collection('users').doc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return UserModel.fromMap(doc.data()!, doc.id);
    });
  }

  static const int _maxStoredCheckIns = 60;

  /// Appends a daily check-in to the user's health profile and keeps the
  /// legacy `stress_level_index` in sync.
  static Future<void> addHealthCheckIn(String userId, HealthCheckIn checkIn) {
    return _updateHealthProfile(userId, (profile) {
      final all = [...profile.checkIns, checkIn];
      final capped = all.length > _maxStoredCheckIns
          ? all.sublist(all.length - _maxStoredCheckIns)
          : all;
      return profile.copyWith(
        checkIns: capped,
        stressLevelIndex: checkIn.stress < 1 ? 1 : checkIn.stress,
      );
    });
  }

  static Future<void> logRuqyahSession(String userId, RuqyahAudioLog log) {
    return _updateHealthProfile(
      userId,
      (profile) =>
          profile.copyWith(ruqyahAudioLogs: [...profile.ruqyahAudioLogs, log]),
    );
  }

  /// Read-modify-write of `health_profile` inside a transaction so
  /// concurrent writers (check-in vs. audio log) don't drop each other's data.
  static Future<void> _updateHealthProfile(
    String userId,
    HealthProfile Function(HealthProfile current) change,
  ) {
    final ref = _firestore.collection('users').doc(userId);
    return _firestore.runTransaction((tx) async {
      final doc = await tx.get(ref);
      final data = doc.data();
      final current = data?['health_profile'] != null
          ? HealthProfile.fromMap(
              Map<String, dynamic>.from(data!['health_profile']),
            )
          : HealthProfile.empty();
      tx.set(ref, {
        'health_profile': change(current).toMap(),
        'updated_at': DateTime.now().toIso8601String(),
      }, SetOptions(merge: true));
    });
  }

  // 2. Therapists Collection (/therapists/{therapist_id})
  static Stream<List<TherapistModel>> getTherapistsStream({
    String? specialty,
    String? city,
  }) {
    Query query = _firestore.collection('therapists');
    if (specialty != null && specialty.isNotEmpty) {
      query = query.where('specialties', arrayContains: specialty);
    }
    if (city != null && city.isNotEmpty) {
      query = query.where('location.city', isEqualTo: city);
    }
    return query.snapshots().map((snapshot) {
      return snapshot.docs
          .map(
            (doc) => TherapistModel.fromMap(
              doc.data() as Map<String, dynamic>,
              doc.id,
            ),
          )
          .toList();
    });
  }

  // 3. Appointments Collection (/appointments/{appointment_id})
  static Future<void> createAppointment(AppointmentModel appointment) async {
    await _firestore
        .collection('appointments')
        .doc(appointment.appointmentId)
        .set(appointment.toFirestore());
  }

  static Stream<List<AppointmentModel>> getPatientAppointments(
    String patientId,
  ) {
    return _firestore
        .collection('appointments')
        .where('patient_id', isEqualTo: patientId)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
              .toList();
        });
  }

  // Wallpapers (/wallpapers/{id}), uploaded from the admin panel. Hiding and
  // ordering happen on the device (WallpaperModel.visible), so no composite
  // index is needed.
  static Stream<List<WallpaperModel>> getWallpapersStream() {
    return _firestore.collection('wallpapers').snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => WallpaperModel.fromMap(doc.data(), doc.id))
          .toList();
    });
  }

  // 4. Courses Collection (/courses/{course_id}). A malformed doc is logged
  // and skipped rather than failing the whole snapshot.
  static Stream<List<CourseModel>> getCoursesStream() {
    return _firestore.collection('courses').snapshots().map((snapshot) {
      return parseDocs(
        snapshot.docs.map((doc) => (id: doc.id, data: doc.data())),
        CourseModel.fromMap,
        label: 'courses',
      );
    });
  }

  // Free Learn lessons (/learn_lessons/{id}). Ordered on the device by
  // `order` then id, so no Firestore index is needed. A malformed doc is
  // logged and skipped rather than failing the whole snapshot.
  static Stream<List<LearnLesson>> getLearnLessonsStream() {
    return _firestore.collection('learn_lessons').snapshots().map((snapshot) {
      return parseDocs(
        snapshot.docs.map((doc) => (id: doc.id, data: doc.data())),
        LearnLesson.fromMap,
        label: 'learn_lessons',
      )..sort(LearnLesson.compareByOrder);
    });
  }

  // Ruqyah guide topics from the admin site (/ruqyah_topics/{id}). Merged
  // over the built-in guide by RuqyahTopicSource; a malformed doc is skipped.
  static Stream<List<RuqyahGuideTopic>> getRuqyahTopicsStream() {
    return _firestore.collection('ruqyah_topics').snapshots().map((snapshot) {
      return parseDocs(
        snapshot.docs.map((doc) => (id: doc.id, data: doc.data())),
        RuqyahGuideTopic.fromMap,
        label: 'ruqyah_topics',
      );
    });
  }

  static Future<void> saveCourseEnrollment(
    String courseId,
    CourseEnrollment enrollment,
  ) async {
    await _firestore
        .collection('courses')
        .doc(courseId)
        .collection('enrollments')
        .doc(enrollment.userId)
        .set(enrollment.toFirestore(), SetOptions(merge: true));
  }

  // The signed-in user's enrollment doc; null until they have one.
  static Stream<CourseEnrollment?> watchCourseEnrollment(
    String courseId,
    String uid,
  ) {
    return _firestore
        .collection('courses')
        .doc(courseId)
        .collection('enrollments')
        .doc(uid)
        .snapshots()
        .map((doc) {
          final data = doc.data();
          return doc.exists && data != null
              ? CourseEnrollment.fromMap(data)
              : null;
        });
  }

  // 5. Orders Collection (/orders/{order_id})
  static Future<void> createOrder(OrderModel order) async {
    await _firestore
        .collection('orders')
        .doc(order.orderId)
        .set(order.toFirestore());
  }
}
