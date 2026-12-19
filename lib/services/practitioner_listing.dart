import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/therapist_model.dart';
import '../screens/tabs/bookings_tab.dart' show Therapist;

/// Days as stored in `scheduling.weekly_hours`, Monday first.
const kWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// The marketplace's categories; a listing's specialties come from here.
const kSpecialties = [
  'Ruqyah',
  'Hijama',
  'Acupuncture',
  'Acupressure',
  'Ayurvedic',
  'Unani',
  'Medicine',
  'Pathology',
  'Counseling',
];

/// The kinds of provider the Doctors screen lists, as stored account roles.
const kProviderTypes = [
  'raki',
  'therapist',
  'doctor',
  'hakim',
  'physiotherapist',
  'psychiatrist',
];

/// The best guess for a listing that does not say what kind of provider it is.
String providerTypeFor(String specialty) => switch (specialty) {
  'Ruqyah' => 'raki',
  'Medicine' || 'Pathology' => 'doctor',
  'Unani' => 'hakim',
  'Counseling' => 'psychiatrist',
  _ => 'therapist',
};

/// What a practitioner of [role] most likely offers; they can change it.
List<String> defaultSpecialtiesFor(String role) => switch (role) {
  'raki' => ['Ruqyah'],
  'therapist' => ['Ruqyah', 'Hijama', 'Acupuncture'],
  'doctor' => ['Medicine'],
  'hakim' => ['Unani'],
  'physiotherapist' => ['Acupressure'],
  'psychiatrist' => ['Counseling'],
  _ => [],
};

/// What the practitioner types into the listing form.
class ListingDraft {
  final String name;
  final List<String> specialties;
  final int experienceYears;
  final int fee;
  final String city;
  final String address;
  final String imageUrl;
  final Map<String, List<String>> weeklyHours;
  final String practitionerType;

  const ListingDraft({
    required this.name,
    required this.specialties,
    required this.experienceYears,
    required this.fee,
    required this.city,
    required this.address,
    required this.imageUrl,
    required this.weeklyHours,
    this.practitionerType = '',
  });
}

final _slot = RegExp(r'^\d{1,2}:\d{2} (AM|PM)$');

/// Field key to message; empty means the draft can be saved.
Map<String, String> validateListing(ListingDraft d) {
  final errors = <String, String>{};
  final name = d.name.trim();
  if (name.length < 2 || name.length > 80) {
    errors['name'] = 'Enter your name (2 to 80 letters).';
  }
  if (d.specialties.isEmpty || !d.specialties.every(kSpecialties.contains)) {
    errors['specialties'] = 'Choose at least one specialty.';
  }
  if (d.fee < 1 || d.fee > 1000000) {
    errors['fee'] = 'Enter a fee above zero.';
  }
  if (d.experienceYears < 0 || d.experienceYears > 70) {
    errors['experience'] = 'Enter your years of experience (0 to 70).';
  }
  if (d.city.trim().isEmpty) errors['city'] = 'Enter your city.';
  final slots = d.weeklyHours.values.expand((s) => s);
  if (slots.isEmpty ||
      !slots.every(_slot.hasMatch) ||
      !d.weeklyHours.keys.every(kWeekdays.contains)) {
    errors['hours'] = 'Pick at least one time you are available.';
  }
  return errors;
}

/// Where listings (`therapists/{practitioner uid}`) are kept. Faked in tests.
abstract class ListingRepository {
  /// The practitioner's own listing, or null before they make one.
  Stream<TherapistModel?> watch(String uid);

  /// Makes a listing that waits for an admin's approval.
  Future<void> create(String uid, ListingDraft d);

  Future<void> update(String uid, ListingDraft d);

  Future<void> saveHours(String uid, Map<String, List<String>> hours);

  /// Listings an admin has approved: the ones patients may see.
  Stream<List<TherapistModel>> approved();
}

class FirestoreListingRepository implements ListingRepository {
  const FirestoreListingRepository();

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('therapists');

  @override
  Stream<TherapistModel?> watch(String uid) => _col.doc(uid).snapshots().map(
    (doc) => doc.exists && doc.data() != null
        ? TherapistModel.fromMap(doc.data()!, doc.id)
        : null,
  );

  @override
  Future<void> create(String uid, ListingDraft d) => _col
      .doc(uid)
      .set(
        TherapistModel(
          therapistId: uid,
          practitionerType: d.practitionerType,
          name: d.name.trim(),
          profileImageUrl: d.imageUrl.trim(),
          specialties: d.specialties,
          experienceYears: d.experienceYears,
          // Only an admin can approve, set a rating or count reviews.
          verifiedStatus: 'pending',
          rating: 0,
          totalReviews: 0,
          location: TherapistLocation(
            city: d.city.trim(),
            chamberAddress: d.address.trim(),
            latitude: 23.7937,
            longitude: 90.4066,
          ),
          scheduling: TherapistScheduling(
            weeklyHours: d.weeklyHours,
            bookedSlots: const [],
          ),
          pricePerSession: d.fee.toDouble(),
          createdAt: DateTime.now(),
        ).toFirestore(),
      );

  // Only the keys a practitioner owns; never the approval, rating or reviews.
  @override
  Future<void> update(String uid, ListingDraft d) => _col.doc(uid).update({
    'name': d.name.trim(),
    if (d.practitionerType.isNotEmpty)
      'practitioner_type': d.practitionerType,
    'profile_image_url': d.imageUrl.trim(),
    'specialties': d.specialties,
    'experience_years': d.experienceYears,
    'price_per_session': d.fee.toDouble(),
    'location.city': d.city.trim(),
    'location.chamber_address': d.address.trim(),
    'scheduling.weekly_hours': d.weeklyHours,
  });

  @override
  Future<void> saveHours(String uid, Map<String, List<String>> hours) =>
      _col.doc(uid).update({'scheduling.weekly_hours': hours});

  @override
  Stream<List<TherapistModel>> approved() => _col
      .where('verified_status', whereIn: ['verified_basic', 'verified_gold'])
      .snapshots()
      .map((snap) {
        // One malformed listing must not hide everybody else's.
        final out = <TherapistModel>[];
        for (final d in snap.docs) {
          try {
            out.add(TherapistModel.fromMap(d.data(), d.id));
          } catch (_) {}
        }
        return out;
      });
}

/// A listing as the patient marketplace draws it.
Therapist toMarketplace(TherapistModel m) => Therapist(
  id: m.therapistId,
  name: m.name,
  title: m.specialties.join(', '),
  rating: m.rating,
  reviewsCount: m.totalReviews,
  experience: '${m.experienceYears}+ yrs exp',
  distance: '-',
  languages: const [],
  nextSlot: '',
  price: m.pricePerSession.round(),
  isVerified: m.verifiedStatus != 'pending',
  avatarUrl: m.profileImageUrl,
  category: m.specialties.isEmpty ? '' : m.specialties.first,
  latitude: m.location.latitude,
  longitude: m.location.longitude,
  weeklyHours: m.scheduling.weeklyHours,
  providerType: m.practitionerType.isNotEmpty
      ? m.practitionerType
      : providerTypeFor(m.specialties.isEmpty ? '' : m.specialties.first),
);
