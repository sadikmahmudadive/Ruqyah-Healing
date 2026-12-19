import 'package:flutter/material.dart';
import 'package:ruqyahhealing/services/booking_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/book_appointment_screen.dart';
import 'package:ruqyahhealing/screens/therapist_marketplace_screen.dart';
import 'package:ruqyahhealing/services/practitioner_listing.dart';

import 'support/fake_practitioner.dart';

void main() {
  Future<void> openMarketplace(WidgetTester tester, FakeListings listings) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: TherapistMarketplaceScreen(listings: listings)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
  }

  group('marketplace', () {
    testWidgets('an approved listing appears next to the samples', (
      tester,
    ) async {
      final listings = FakeListings(
        approvedOnes: [
          listingModel(id: 'u1', name: 'Ustadh Karim', status: 'verified_basic'),
        ],
      );
      await openMarketplace(tester, listings);
      expect(find.text('Ustadh Karim'), findsOneWidget);
      expect(find.text('Dr. Salma Rahman'), findsOneWidget);
    });

    testWidgets('a listing waiting for approval is not shown', (tester) async {
      final listings = FakeListings(
        approvedOnes: [listingModel(id: 'u2', name: 'Not Yet', status: 'pending')],
      );
      await openMarketplace(tester, listings);
      expect(find.text('Not Yet'), findsNothing);
    });

    testWidgets('the samples still show when the listings cannot load', (
      tester,
    ) async {
      final listings = FakeListings()..approvedFails = true;
      await openMarketplace(tester, listings);
      expect(find.text('Dr. Salma Rahman'), findsOneWidget);
    });
  });

  group('booking times', () {
    Future<void> openBooking(
      WidgetTester tester,
      Map<String, List<String>>? hours,
    ) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: BookAppointmentScreen(
            therapistId: 'u1',
            therapistName: 'Ustadh Karim',
            weeklyHours: hours,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('only the practitioner\'s own times are offered', (
      tester,
    ) async {
      await openBooking(tester, {for (final d in kWeekdays) d: ['9:00 AM']});
      expect(find.text('9:00 AM'), findsOneWidget);
      expect(find.text('10:30 AM'), findsNothing);
    });

    testWidgets('a listing with no hours offers no times, not the defaults', (
      tester,
    ) async {
      await openBooking(tester, {});
      expect(find.text('No times available this day'), findsOneWidget);
      expect(find.text('10:30 AM'), findsNothing);
    });

    testWidgets('without listing hours the fixed times stay', (tester) async {
      await openBooking(tester, null);
      expect(find.text('10:30 AM'), findsOneWidget);
    });
  });

  group('slots across days', () {
    test('a chosen time that the new day does not offer is dropped', () {
      expect(keepOrPickSlot('9:00 AM', ['3:00 PM'], (_) => true), '3:00 PM');
      expect(keepOrPickSlot('9:00 AM', [], (_) => true), isNull);
    });

    test('a chosen time that the new day offers is kept', () {
      expect(
        keepOrPickSlot('3:00 PM', ['9:00 AM', '3:00 PM'], (_) => true),
        '3:00 PM',
      );
    });

    test('a time that has passed is replaced by the next free one', () {
      expect(
        keepOrPickSlot('9:00 AM', ['9:00 AM', '3:00 PM'], (s) => s != '9:00 AM'),
        '3:00 PM',
      );
    });

    test('a slot that is not a time is not valid', () {
      expect(isValidSlot('9:00 AM'), true);
      expect(isValidSlot('14:00'), false);
      expect(isValidSlot('9:00am'), false);
    });
  });
}
