import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/therapist_model.dart';
import 'package:ruqyahhealing/services/practitioner_listing.dart';

ListingDraft draft({
  String name = 'Ustadh Karim',
  List<String> specialties = const ['Ruqyah'],
  int fee = 1200,
  int experienceYears = 5,
  String city = 'Dhaka',
  Map<String, List<String>> hours = const {
    'Mon': ['9:00 AM', '10:30 AM'],
  },
}) => ListingDraft(
  name: name,
  specialties: specialties,
  experienceYears: experienceYears,
  fee: fee,
  city: city,
  address: 'Road 5',
  imageUrl: '',
  weeklyHours: hours,
);

void main() {
  test('each role starts with its own specialties', () {
    expect(defaultSpecialtiesFor('raki'), ['Ruqyah']);
    expect(defaultSpecialtiesFor('therapist'), [
      'Ruqyah',
      'Hijama',
      'Acupuncture',
    ]);
    expect(defaultSpecialtiesFor('doctor'), ['Medicine']);
    expect(defaultSpecialtiesFor('hakim'), ['Unani']);
    expect(defaultSpecialtiesFor('physiotherapist'), ['Acupressure']);
    expect(defaultSpecialtiesFor('psychiatrist'), ['Counseling']);
    expect(defaultSpecialtiesFor('patient'), isEmpty);
  });

  group('validateListing', () {
    test('accepts a good draft', () {
      expect(validateListing(draft()), isEmpty);
    });

    test('refuses a fee that is zero or negative', () {
      expect(validateListing(draft(fee: 0)), contains('fee'));
      expect(validateListing(draft(fee: -5)), contains('fee'));
      expect(validateListing(draft(fee: 1000001)), contains('fee'));
    });

    test('refuses a name of only spaces or one letter', () {
      expect(validateListing(draft(name: '   ')), contains('name'));
      expect(validateListing(draft(name: 'A')), contains('name'));
    });

    test('needs at least one known specialty', () {
      expect(validateListing(draft(specialties: [])), contains('specialties'));
      expect(
        validateListing(draft(specialties: ['Magic'])),
        contains('specialties'),
      );
    });

    test('needs a city and sensible experience', () {
      expect(validateListing(draft(city: ' ')), contains('city'));
      expect(validateListing(draft(experienceYears: -1)), contains('experience'));
      expect(validateListing(draft(experienceYears: 71)), contains('experience'));
    });

    test('needs real slots on real weekdays', () {
      expect(validateListing(draft(hours: {})), contains('hours'));
      expect(
        validateListing(draft(hours: {'Mon': []})),
        contains('hours'),
      );
      expect(
        validateListing(draft(hours: {'Mon': ['25pm']})),
        contains('hours'),
      );
      expect(
        validateListing(draft(hours: {'Monday': ['9:00 AM']})),
        contains('hours'),
      );
    });
  });

  group('toMarketplace', () {
    TherapistModel model({
      List<String> specialties = const ['Hijama', 'Ruqyah'],
      String status = 'verified_basic',
      Map<String, List<String>> hours = const {
        'Tue': ['3:00 PM'],
      },
    }) => TherapistModel(
      therapistId: 'uid1',
      name: 'Dr Noor',
      profileImageUrl: '',
      specialties: specialties,
      experienceYears: 7,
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
      pricePerSession: 900,
      createdAt: DateTime(2026),
    );

    test('maps the fields the marketplace shows', () {
      final t = toMarketplace(model());
      expect(t.id, 'uid1');
      expect(t.category, 'Hijama');
      expect(t.title, 'Hijama, Ruqyah');
      expect(t.price, 900);
      expect(t.isVerified, isTrue);
      expect(t.weeklyHours, {
        'Tue': ['3:00 PM'],
      });
    });

    test('a listing with no specialties does not break the list', () {
      final t = toMarketplace(model(specialties: []));
      expect(t.category, '');
      expect(t.title, '');
    });

    test('pending is not shown as verified', () {
      expect(toMarketplace(model(status: 'pending')).isVerified, isFalse);
    });
  });
}
