import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/book_appointment_screen.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: const BookAppointmentScreen(),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

Color _label(WidgetTester tester, Finder box) => tester
    .widget<Text>(find.descendant(of: box, matching: find.byType(Text)))
    .style!
    .color!;

void main() {
  testWidgets('selected calendar day is tinted, not solid green', (
    tester,
  ) async {
    await _open(tester);
    final days = find.descendant(
      of: find.byType(GridView),
      matching: find.byWidgetPredicate((w) {
        final d = w is Container ? w.decoration : null;
        return d is BoxDecoration &&
            d.shape == BoxShape.circle &&
            d.color != null &&
            d.color != Colors.transparent;
      }),
    );
    expect(days, findsOneWidget);
    final d = tester.widget<Container>(days).decoration as BoxDecoration;
    expect(d.color, AppColors.lightContainerBg);
    expect((d.border as Border).top.color, AppColors.primaryGreen);
    final ink = _label(tester, days);
    expect(ink, AppColors.primaryGreen);
    expect(_contrast(ink, d.color!), greaterThanOrEqualTo(4.5));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('In-person / Video Call switch is tinted, not solid green', (
    tester,
  ) async {
    await _open(tester);
    BoxDecoration option(String label) =>
        tester
                .widget<AnimatedContainer>(
                  find
                      .ancestor(
                        of: find.text(label),
                        matching: find.byType(AnimatedContainer),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    for (final pick in ['In-person', 'Video Call']) {
      await tester.tap(find.text(pick));
      await tester.pump(const Duration(milliseconds: 300));
      final on = option(pick);
      expect(on.color, AppColors.lightContainerBg);
      expect((on.border as Border).top.color, AppColors.primaryGreen);
      final ink = tester.widget<Text>(find.text(pick)).style!.color!;
      expect(ink, AppColors.primaryGreen);
      expect(_contrast(ink, on.color!), greaterThanOrEqualTo(4.5));
      final other = option(pick == 'In-person' ? 'Video Call' : 'In-person');
      expect(other.color, Colors.transparent);
    }
    final icon = tester.widget<Icon>(
      find.byIcon(Icons.desktop_windows_outlined),
    );
    expect(icon.color, AppColors.primaryGreen);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('time slots use the card tint; the picked one is outlined', (
    tester,
  ) async {
    await _open(tester);
    final slots = find.descendant(
      of: find.byType(GridView),
      matching: find.byType(AnimatedContainer),
    );
    expect(slots, findsWidgets);
    var picked = 0;
    for (final el in slots.evaluate()) {
      final d = (el.widget as AnimatedContainer).decoration as BoxDecoration;
      expect(d.color, AppColors.lightCardBg);
      if ((d.border as Border).top.color == AppColors.primaryGreen) {
        picked++;
        final ink = _label(tester, find.byElementPredicate((e) => e == el));
        expect(ink, AppColors.primaryGreen);
      }
    }
    expect(picked, 1);
    await tester.pump(const Duration(seconds: 5));
  });
}
