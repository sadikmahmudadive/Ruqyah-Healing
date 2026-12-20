import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/acupuncture_point_map_screen.dart';
import 'package:ruqyahhealing/screens/audio_library_screen.dart';
import 'package:ruqyahhealing/screens/community_screen.dart';
import 'package:ruqyahhealing/screens/notification_screen.dart';
import 'package:ruqyahhealing/screens/therapist_marketplace_screen.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

/// The chip holding [label]: its closest filled box is chip-sized.
(Finder, BoxDecoration) _chip(WidgetTester tester, String label) {
  for (final el in find.text(label).evaluate()) {
    final text = find.byElementPredicate((e) => e == el);
    final boxes = find.ancestor(of: text, matching: find.byType(Container));
    for (final c in boxes.evaluate()) {
      final d = (c.widget as Container).decoration;
      if (d is! BoxDecoration || d.color == null) continue;
      if ((c.size?.height ?? 999) < 60) return (text, d);
      break;
    }
  }
  throw StateError('no chip labelled $label');
}

/// Selected filter chips match the Bookings pill: pale card fill,
/// green outline, deep green label.
void _expectTinted(WidgetTester tester, String label) {
  final (text, box) = _chip(tester, label);
  expect(box.color, AppColors.lightCardBg);
  expect((box.border as Border).top.color, AppColors.primaryGreen);
  final ink =
      tester.widget<Text>(text).style?.color ??
      DefaultTextStyle.of(tester.element(text)).style.color!;
  expect(ink, AppColors.primaryGreen);
  expect(_contrast(ink, box.color!), greaterThanOrEqualTo(4.5));
}

void main() {
  final screens = <String, (Widget, String, String?)>{
    'Find a Practitioner': (
      const TherapistMarketplaceScreen.doctors(),
      'All',
      null,
    ),
    'Notifications': (const NotificationScreen(), 'All', null),
    'Audio Library': (const AudioLibraryScreen(), 'All', null),
    'Community': (const CommunityScreen(), 'All', null),
    'Acupuncture': (const AcupuncturePointMapScreen(), 'Head', 'Head'),
  };
  for (final dark in [false, true]) {
    for (final e in screens.entries) {
      testWidgets('${e.key} selected chip is tinted (dark: $dark)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(800, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final (screen, label, tap) = e.value;
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            home: screen,
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        if (tap != null) {
          await tester.tap(_chip(tester, tap).$1);
          await tester.pump(const Duration(seconds: 1));
        }
        _expectTinted(tester, label);
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
