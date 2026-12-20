import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/order_tracking_screen.dart';
import 'package:ruqyahhealing/screens/tabs/bookings_tab.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('light cards carry the pale green of the background', () {
    final c = AppColors.lightCardBg;
    // Visibly tinted: blue sits well below green, unlike near-white.
    expect(c.g - c.b, greaterThanOrEqualTo(0.05));
    expect(c.g, greaterThan(c.r));
  });

  test('every text colour stays readable on the tinted cards', () {
    for (final t in [
      AppColors.lightTextPrimary,
      AppColors.lightTextSecondary,
      AppColors.lightTextMuted,
    ]) {
      expect(_contrast(t, AppColors.lightCardBg), greaterThanOrEqualTo(4.5));
    }
  });

  for (final dark in [false, true]) {
    testWidgets(
      'selected Bookings filter pill is tinted and readable (dark: $dark)',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            home: const BookingsTab(),
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        final pill = tester.widget<AnimatedContainer>(
          find
              .ancestor(
                of: find.text('Upcoming'),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        final fill = (pill.decoration as BoxDecoration).color!;
        expect(fill, AppColors.lightCardBg);
        final label = tester.widget<Text>(find.text('Upcoming'));
        expect(
          _contrast(label.style!.color!, fill),
          greaterThanOrEqualTo(4.5),
        );
        await tester.pump(const Duration(seconds: 5));
      },
    );

    testWidgets(
      'unselected Bookings pills use the card tint (dark: $dark)',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            home: const BookingsTab(),
          ),
        );
        await tester.pump(const Duration(seconds: 2));
        final card = dark ? AppColors.darkCardBg : AppColors.lightCardBg;
        // Darkest band of the page behind the pills before any scroll.
        final band = dark ? const Color(0xFF3E4E40) : const Color(0xFF809178);
        for (final tab in ['Completed', 'Cancelled']) {
          final pill = tester.widget<AnimatedContainer>(
            find
                .ancestor(
                  of: find.text(tab),
                  matching: find.byType(AnimatedContainer),
                )
                .first,
          );
          final fill = (pill.decoration as BoxDecoration).color!;
          expect(fill.withValues(alpha: 1), card);
          final seen = Color.alphaBlend(fill, band);
          final label = tester.widget<Text>(find.text(tab));
          expect(
            _contrast(label.style!.color!, seen),
            greaterThanOrEqualTo(4.5),
          );
        }
        await tester.pump(const Duration(seconds: 5));
      },
    );
  }

  testWidgets('always-light screens use the card colour, not white', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const OrderTrackingScreen(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final whiteCards = tester
        .widgetList<Container>(find.byType(Container))
        .where((c) {
          final d = c.decoration;
          return d is BoxDecoration &&
              d.color == Colors.white &&
              d.borderRadius != null;
        });
    expect(whiteCards, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });
}
