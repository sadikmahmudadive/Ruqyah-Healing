class UserModel {
  final String userId;
  final String email;
  final String phone;
  final String name;
  final String role; // "patient", "raki", "therapist", "doctor", "hakim", "physiotherapist", "psychiatrist", "admin", "scholar"
  final String fcmToken;
  final DateTime createdAt;
  final DateTime updatedAt;
  final HealthProfile healthProfile;
  final BillingProfile billing;

  const UserModel({
    required this.userId,
    required this.email,
    required this.phone,
    required this.name,
    required this.role,
    this.fcmToken = '',
    required this.createdAt,
    required this.updatedAt,
    required this.healthProfile,
    required this.billing,
  });

  Map<String, dynamic> toFirestore() {
    return {
      'user_id': userId,
      'email': email,
      'phone': phone,
      'name': name,
      'role': role,
      'fcm_token': fcmToken,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'health_profile': healthProfile.toMap(),
      'billing': billing.toMap(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String docId) {
    return UserModel(
      userId: map['user_id'] ?? docId,
      email: map['email'] ?? '',
      phone: map['phone'] ?? '',
      name: map['name'] ?? '',
      role: map['role'] ?? 'patient',
      fcmToken: map['fcm_token'] ?? '',
      createdAt: map['created_at'] != null
          ? DateTime.parse(map['created_at'])
          : DateTime.now(),
      updatedAt: map['updated_at'] != null
          ? DateTime.parse(map['updated_at'])
          : DateTime.now(),
      healthProfile: map['health_profile'] != null
          ? HealthProfile.fromMap(
              Map<String, dynamic>.from(map['health_profile']))
          : HealthProfile.empty(),
      billing: map['billing'] != null
          ? BillingProfile.fromMap(Map<String, dynamic>.from(map['billing']))
          : BillingProfile.empty(),
    );
  }
}

class HealthProfile {
  final List<String> medicalHistory;
  final List<String> allergies;
  final List<String> symptoms;
  final int stressLevelIndex; // 1-10
  final List<String> hijamaPointingHistory;
  final List<String> acupuncturePointLog;
  final List<RuqyahAudioLog> ruqyahAudioLogs;
  final List<String> medications;
  final List<HealthCheckIn> checkIns; // oldest first, capped by the writer

  const HealthProfile({
    required this.medicalHistory,
    required this.allergies,
    required this.symptoms,
    required this.stressLevelIndex,
    required this.hijamaPointingHistory,
    required this.acupuncturePointLog,
    required this.ruqyahAudioLogs,
    this.medications = const [],
    this.checkIns = const [],
  });

  HealthProfile copyWith({
    int? stressLevelIndex,
    List<RuqyahAudioLog>? ruqyahAudioLogs,
    List<HealthCheckIn>? checkIns,
  }) {
    return HealthProfile(
      medicalHistory: medicalHistory,
      allergies: allergies,
      symptoms: symptoms,
      stressLevelIndex: stressLevelIndex ?? this.stressLevelIndex,
      hijamaPointingHistory: hijamaPointingHistory,
      acupuncturePointLog: acupuncturePointLog,
      ruqyahAudioLogs: ruqyahAudioLogs ?? this.ruqyahAudioLogs,
      medications: medications,
      checkIns: checkIns ?? this.checkIns,
    );
  }

  factory HealthProfile.empty() {
    return const HealthProfile(
      medicalHistory: [],
      allergies: [],
      symptoms: [],
      stressLevelIndex: 5,
      hijamaPointingHistory: [],
      acupuncturePointLog: [],
      ruqyahAudioLogs: [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'medical_history': medicalHistory,
      'allergies': allergies,
      'symptoms': symptoms,
      'stress_level_index': stressLevelIndex,
      'hijama_pointing_history': hijamaPointingHistory,
      'acupuncture_point_log': acupuncturePointLog,
      'ruqyah_audio_logs': ruqyahAudioLogs.map((e) => e.toMap()).toList(),
      'medications': medications,
      'check_ins': checkIns.map((e) => e.toMap()).toList(),
    };
  }

  factory HealthProfile.fromMap(Map<String, dynamic> map) {
    return HealthProfile(
      medicalHistory: List<String>.from(map['medical_history'] ?? []),
      allergies: List<String>.from(map['allergies'] ?? []),
      symptoms: List<String>.from(map['symptoms'] ?? []),
      stressLevelIndex: map['stress_level_index'] ?? 5,
      hijamaPointingHistory:
          List<String>.from(map['hijama_pointing_history'] ?? []),
      acupuncturePointLog:
          List<String>.from(map['acupuncture_point_log'] ?? []),
      ruqyahAudioLogs: (map['ruqyah_audio_logs'] as List? ?? [])
          .map((e) => RuqyahAudioLog.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      medications: List<String>.from(map['medications'] ?? []),
      checkIns: (map['check_ins'] as List? ?? [])
          .map((e) => HealthCheckIn.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

/// One daily self-report. All levels are on a 0-10 scale: pain and stress
/// (10 = worst) and sleep quality (10 = best).
class HealthCheckIn {
  final String date; // ISO-8601
  final int pain;
  final int stress;
  final int sleep;
  final String notes;
  final List<String> redFlags;

  const HealthCheckIn({
    required this.date,
    required this.pain,
    required this.stress,
    required this.sleep,
    this.notes = '',
    this.redFlags = const [],
  });

  DateTime? get timestamp => DateTime.tryParse(date);

  Map<String, dynamic> toMap() {
    return {
      'date': date,
      'pain': pain,
      'stress': stress,
      'sleep': sleep,
      'notes': notes,
      'red_flags': redFlags,
    };
  }

  factory HealthCheckIn.fromMap(Map<String, dynamic> map) {
    return HealthCheckIn(
      date: map['date'] ?? '',
      pain: (map['pain'] ?? 0).toInt(),
      stress: (map['stress'] ?? 0).toInt(),
      sleep: (map['sleep'] ?? 0).toInt(),
      notes: map['notes'] ?? '',
      redFlags: List<String>.from(map['red_flags'] ?? []),
    );
  }
}

class RuqyahAudioLog {
  final String audioId;
  final int listenDurationSec;
  final String date;

  const RuqyahAudioLog({
    required this.audioId,
    required this.listenDurationSec,
    required this.date,
  });

  Map<String, dynamic> toMap() {
    return {
      'audio_id': audioId,
      'listen_duration_sec': listenDurationSec,
      'date': date,
    };
  }

  factory RuqyahAudioLog.fromMap(Map<String, dynamic> map) {
    return RuqyahAudioLog(
      audioId: map['audio_id'] ?? '',
      listenDurationSec: map['listen_duration_sec'] ?? 0,
      date: map['date'] ?? '',
    );
  }
}

class BillingProfile {
  final String subscriptionType; // "free", "premium_monthly", "premium_yearly"
  final DateTime? subscriptionActiveUntil;
  final List<SavedPaymentMethod> savedPaymentMethods;

  const BillingProfile({
    required this.subscriptionType,
    this.subscriptionActiveUntil,
    required this.savedPaymentMethods,
  });

  factory BillingProfile.empty() {
    return const BillingProfile(
      subscriptionType: 'free',
      subscriptionActiveUntil: null,
      savedPaymentMethods: [],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'subscription_type': subscriptionType,
      'subscription_active_until': subscriptionActiveUntil?.toIso8601String(),
      'saved_payment_methods':
          savedPaymentMethods.map((e) => e.toMap()).toList(),
    };
  }

  factory BillingProfile.fromMap(Map<String, dynamic> map) {
    return BillingProfile(
      subscriptionType: map['subscription_type'] ?? 'free',
      subscriptionActiveUntil: map['subscription_active_until'] != null
          ? DateTime.parse(map['subscription_active_until'])
          : null,
      savedPaymentMethods: (map['saved_payment_methods'] as List? ?? [])
          .map((e) => SavedPaymentMethod.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class SavedPaymentMethod {
  final String gateway;
  final String token;

  const SavedPaymentMethod({
    required this.gateway,
    required this.token,
  });

  Map<String, dynamic> toMap() {
    return {
      'gateway': gateway,
      'token': token,
    };
  }

  factory SavedPaymentMethod.fromMap(Map<String, dynamic> map) {
    return SavedPaymentMethod(
      gateway: map['gateway'] ?? '',
      token: map['token'] ?? '',
    );
  }
}
