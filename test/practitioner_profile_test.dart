import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/practitioner/listing_setup_screen.dart';
import 'package:ruqyahhealing/screens/practitioner/listing_status.dart';
import 'package:ruqyahhealing/screens/practitioner/practitioner_profile_tab.dart';
import 'package:ruqyahhealing/services/app_role.dart';
import 'package:ruqyahhealing/services/symptom_journal.dart';

import 'support/fake_practitioner.dart';

const raki = JournalUser(uid: 'p1', name: 'Ustadh Karim', role: 'raki');

void main() {
  tearDown(() => viewAsPatient.value = false);

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('status card', () {
    Future<void> show(WidgetTester tester, listing, [VoidCallback? onSetUp]) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListingStatusCard(
                listing: listing,
                onSetUp: onSetUp ?? () {},
              ),
            ),
          ),
        );

    testWidgets('no listing invites the practitioner to set one up', (
      tester,
    ) async {
      var tapped = false;
      await show(tester, null, () => tapped = true);
      await tester.tap(find.text('Set up your listing'));
      expect(tapped, isTrue);
    });

    testWidgets('pending says patients cannot find them yet', (tester) async {
      await show(tester, listingModel(status: 'pending'));
      expect(
        find.text('Waiting for approval. Patients cannot find you yet.'),
        findsOneWidget,
      );
    });

    testWidgets('approved shows as verified', (tester) async {
      await show(tester, listingModel(status: 'verified_basic'));
      expect(find.text('Verified'), findsOneWidget);
      await show(tester, listingModel(status: 'verified_gold'));
      await tester.pump();
      expect(find.text('Verified gold'), findsOneWidget);
    });
  });

  group('setup form', () {
    late FakeListings listings;
    Object? popped = 'unset';

    Future<void> open(WidgetTester tester, {existing}) async {
      bigScreen(tester);
      listings = FakeListings();
      popped = 'unset';
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => popped = await Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => ListingSetupScreen(
                    uid: 'p1',
                    role: 'raki',
                    name: '',
                    repository: listings,
                    existing: existing,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> fill(
      WidgetTester tester, {
      String name = 'Ustadh Karim',
      String years = '4',
      String fee = '1500',
      String city = 'Dhaka',
    }) async {
      await tester.enterText(find.byKey(const ValueKey('field_name')), name);
      await tester.enterText(find.byKey(const ValueKey('field_years')), years);
      await tester.enterText(find.byKey(const ValueKey('field_fee')), fee);
      await tester.enterText(find.byKey(const ValueKey('field_city')), city);
    }

    Future<void> save(WidgetTester tester) async {
      await tester.ensureVisible(find.byKey(const ValueKey('save_listing')));
      await tester.tap(find.byKey(const ValueKey('save_listing')));
      await tester.pumpAndSettle();
    }

    testWidgets('a name of only spaces writes nothing', (tester) async {
      await open(tester);
      await fill(tester, name: '   ');
      await save(tester);
      expect(find.text('Enter your name (2 to 80 letters).'), findsOneWidget);
      expect(listings.created, isEmpty);
    });

    testWidgets('a fee that is zero or not a number is refused', (
      tester,
    ) async {
      await open(tester);
      for (final fee in ['0', 'abc', '-3']) {
        await fill(tester, fee: fee);
        await save(tester);
        expect(find.text('Enter a fee above zero.'), findsOneWidget, reason: fee);
      }
      expect(listings.created, isEmpty);
    });

    testWidgets('a good form creates the listing once and closes', (
      tester,
    ) async {
      await open(tester);
      await fill(tester, name: '  Ustadh Karim ');
      await save(tester);
      final d = listings.created.single;
      expect((d.name.trim(), d.fee, d.experienceYears, d.city), (
        'Ustadh Karim',
        1500,
        4,
        'Dhaka',
      ));
      expect(d.specialties, ['Ruqyah']); // a raki's default
      expect(listings.updated, isEmpty);
      expect(popped, true);
    });

    testWidgets('editing an existing listing updates it, not creates', (
      tester,
    ) async {
      await open(tester, existing: listingModel(name: 'Ustadh Karim', fee: 900));
      expect(find.text('900'), findsOneWidget); // prefilled fee
      await tester.enterText(find.byKey(const ValueKey('field_fee')), '950');
      await save(tester);
      expect(listings.created, isEmpty);
      expect(listings.updated.single.fee, 950);
      expect(listings.updated.single.practitionerType, 'raki');
    });
  });

  group('profile', () {
    testWidgets('View as patient switches the app to the patient view', (
      tester,
    ) async {
      bigScreen(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: PractitionerProfileTab(
            me: raki,
            listings: FakeListings(),
            journal: FakePracticeJournal(raki),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ABCD2345'), findsOneWidget); // share code
      await tester.tap(find.text('View as patient'));
      await tester.pump();
      expect(viewAsPatient.value, isTrue);
    });

    testWidgets('shows the listing status', (tester) async {
      bigScreen(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: PractitionerProfileTab(
            me: raki,
            listings: FakeListings(mine: listingModel(status: 'pending')),
            journal: FakePracticeJournal(raki),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Waiting for approval. Patients cannot find you yet.'),
        findsOneWidget,
      );
      expect(find.text('Edit listing'), findsOneWidget);
    });
  });
}
