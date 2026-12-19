import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/models/therapist_model.dart';
import 'package:ruqyahhealing/screens/tabs/bookings_tab.dart' show Therapist;
import 'package:ruqyahhealing/services/practitioner_listing.dart';
import 'package:ruqyahhealing/screens/tabs/services_tab.dart';
import 'package:ruqyahhealing/screens/therapist_marketplace_screen.dart';

import 'support/fake_practitioner.dart';

void main() {
  void tallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> openDoctors(WidgetTester tester, FakeListings listings) async {
    tester.view.physicalSize = const Size(1800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: TherapistMarketplaceScreen.doctors(listings: listings)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('the Doctors screen lists every kind of provider', (tester) async {
    await openDoctors(tester, FakeListings());

    expect(find.text('Find a Practitioner'), findsOneWidget);
    for (final chip in [
      'All',
      'Raki',
      'Therapist',
      'Doctor',
      'Hakim',
      'Physiotherapist',
      'Psychiatrist',
    ]) {
      expect(find.text(chip), findsOneWidget, reason: chip);
    }
    expect(find.text('Dr. Salma Rahman'), findsOneWidget); // raki
    expect(find.text('Dr. Tariqul Islam'), findsOneWidget); // therapist
    expect(find.text('Dr. Maryam Siddiqua'), findsOneWidget); // doctor
    expect(find.text('Hakim Maulana Zaid'), findsOneWidget); // hakim
  });

  testWidgets('a chip narrows the list to that kind of provider', (tester) async {
    await openDoctors(
      tester,
      FakeListings(
        approvedOnes: [
          listingModel(
            id: 'u1',
            name: 'Nadia Karim',
            status: 'verified_basic',
            specialties: const ['Counseling'],
            practitionerType: 'physiotherapist',
          ),
        ],
      ),
    );

    await tester.tap(find.text('Physiotherapist'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Nadia Karim'), findsOneWidget);
    expect(find.text('Dr. Salma Rahman'), findsNothing);

    await tester.tap(find.text('Hakim'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Hakim Maulana Zaid'), findsOneWidget);
    expect(find.text('Nadia Karim'), findsNothing);
  });

  test('a listing saved before types were stored gets one from its specialty', () {
    Therapist of(String specialty) =>
        toMarketplace(listingModel(specialties: [specialty]));
    expect(of('Ruqyah').providerType, 'raki');
    expect(of('Hijama').providerType, 'therapist');
    expect(of('Medicine').providerType, 'doctor');
    expect(of('Unani').providerType, 'hakim');
    expect(of('Counseling').providerType, 'psychiatrist');
  });

  test('the provider type survives being stored', () {
    final stored = listingModel(practitionerType: 'hakim').toFirestore();
    expect(TherapistModel.fromMap(stored, 'x').practitionerType, 'hakim');
  });

  testWidgets('a long one-word service title stays on one line', (tester) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ServicesTab()));
    await tester.pump(const Duration(seconds: 2));

    const title = 'PHYSIOTHERAPY';
    final boxes = tester
        .renderObject<RenderParagraph>(find.text(title))
        .getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: title.length),
        );
    expect(boxes.map((b) => b.top).toSet(), hasLength(1));
  });

  testWidgets('the Services tab opens the doctor marketplace', (tester) async {
    tallPhone(tester);
    await tester.pumpWidget(const MaterialApp(home: ServicesTab()));
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('PRACTITIONERS'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Find a Practitioner'), findsOneWidget);
  });
}
