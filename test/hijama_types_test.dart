import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/data/hijama_types.dart';
import 'package:ruqyahhealing/localization/app_localizations.dart';
import 'package:ruqyahhealing/screens/hijama_hub_screen.dart';
import 'package:ruqyahhealing/services/hijri_date.dart';

void main() {
  tearDown(() => AppLocalizations.setLocale('en'));

  test('every type is written in every language', () {
    expect(kHijamaTypes.length, 35);
    expect(kHijamaTypes.map((t) => t.icon).toSet().length, 35);
    for (final type in kHijamaTypes) {
      expect(type.text.keys, ['en', 'bn', 'ar', 'ur', 'id']);
    }
  });

  testWidgets('cards follow the chosen language', (tester) async {
    AppLocalizations.setLocale('bn');
    await tester.pumpWidget(const MaterialApp(home: HijamaHubScreen()));
    await tester.pumpAndSettle();
    for (final type in kHijamaTypes) {
      expect(find.text(type.name('bn')), findsOneWidget);
      expect(find.text(type.description('bn')), findsOneWidget);
    }
    expect(find.text('Dry Cupping'), findsNothing);
  });

  test('the next sunnah day is a 17th, 19th or 21st', () {
    var day = DateTime(2026, 1, 1);
    for (var i = 0; i < 400; i++) {
      final next = nextSunnahDay(day);
      expect([17, 19, 21], contains(HijriDate.fromGregorian(next).day));
      expect(next.isBefore(day), isFalse);
      expect(next.difference(day).inDays, lessThan(30));
      day = DateTime(day.year, day.month, day.day + 1);
    }
  });

  for (final language in ['en', 'bn', 'ar', 'ur', 'id']) {
    testWidgets('the hub fits a narrow phone in $language', (tester) async {
      AppLocalizations.setLocale(language);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: HijamaHubScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (language != 'en') {
        expect(find.text('Book a Session'), findsNothing);
        expect(find.text('Safety first'), findsNothing);
      }
    });
  }

  testWidgets('search also takes the English name', (tester) async {
    AppLocalizations.setLocale('bn');
    await tester.pumpWidget(const MaterialApp(home: HijamaHubScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('খুঁজুন'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'moxa');
    await tester.pump();
    expect(find.text('মোক্সা কাপিং'), findsOneWidget);
    expect(find.text('ড্রাই কাপিং'), findsNothing);
  });
}
