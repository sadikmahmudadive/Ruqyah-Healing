import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/localization/app_localizations.dart';
import 'package:ruqyahhealing/localization/phrases.dart';
import 'package:ruqyahhealing/screens/therapist_profile_screen.dart';
import 'package:ruqyahhealing/screens/book_appointment_screen.dart';
import 'package:ruqyahhealing/screens/booking_confirmation_screen.dart';
import 'package:ruqyahhealing/screens/hijama_body_map_screen.dart';
import 'package:ruqyahhealing/screens/hijama_session_detail_screen.dart';
import 'package:ruqyahhealing/screens/therapist_marketplace_screen.dart';

void main() {
  // The default test font is far wider than the app's, so load the real ones.
  setUpAll(() async {
    const fonts = {
      'PlusJakartaSans': 'PlusJakartaSans-VariableFont_wght.ttf',
      'Inter': 'Inter-VariableFont_opsz,wght.ttf',
      'Cinzel': 'Cinzel-VariableFont_wght.ttf',
    };
    for (final MapEntry(key: family, value: file) in fonts.entries) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });
  tearDown(() => AppLocalizations.setLocale('en'));

  final screens = <String, (Widget Function(), String)>{
    'body map': (() => const HijamaBodyMapScreen(), 'Hijama Body Map'),
    'session detail': (
      () => const HijamaSessionDetailScreen(),
      'Session Detail & Log',
    ),
    'marketplace': (
      () => const TherapistMarketplaceScreen(),
      'Therapist Marketplace',
    ),
    'therapist profile': (
      () => const TherapistProfileScreen(),
      'Therapist Profile',
    ),
    'book appointment': (
      () => const BookAppointmentScreen(),
      'Book Appointment',
    ),
    'confirm and pay': (
      () => const BookingConfirmationScreen(),
      'Payment Method',
    ),
  };

  for (final MapEntry(key: name, value: (build, title)) in screens.entries) {
    for (final language in ['en', 'bn', 'ar', 'ur', 'id']) {
      testWidgets('$name in $language on a narrow phone', (tester) async {
        AppLocalizations.setLocale(language);
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: [Locale(language)],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: build(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(phrase(title)), findsOneWidget);
        if (language != 'en') expect(find.text(title), findsNothing);
      });
    }
  }
}
