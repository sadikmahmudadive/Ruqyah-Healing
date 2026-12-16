import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/localization/app_localizations.dart';
import 'package:ruqyahhealing/screens/language_onboarding_screen.dart';
import 'package:ruqyahhealing/services/hijri_date.dart';

void main() {
  tearDown(() => AppLocalizations.setLocale('en'));

  test('Indonesian is named and translates', () {
    expect(AppLocalizations.getLanguageName('id'), 'Bahasa Indonesia');
  });

  testWidgets('strings, month names and the picker are in Indonesian', (
    tester,
  ) async {
    AppLocalizations.setLocale('id');
    late String services;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            services = context.tr('services');
            return const SizedBox();
          },
        ),
      ),
    );
    expect(services, 'Layanan');
    expect(
      HijriDate.fromGregorian(DateTime(2026, 12, 15)).monthName('id'),
      'Rajab',
    );

    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: LanguageOnboardingScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Bahasa Indonesia'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
