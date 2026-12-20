import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/hijama_body_map_screen.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:ruqyahhealing/widgets/app_background.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  testWidgets('Hijama Body Map title is readable on the dark top band', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (c, child) => BackgroundFadeScope.wrap(c, child!),
        home: const HijamaBodyMapScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final title = tester.widget<Text>(find.text('Hijama Body Map'));
    final ink = title.style!.color!;
    // Top of the light-mode background, behind the app bar before scrolling.
    for (final band in const [Color(0xFF3D4B3F), Color(0xFF606F5E)]) {
      expect(_contrast(ink, band), greaterThanOrEqualTo(4.5));
    }
    // It follows the shared header colour, like the other screens' titles.
    final element = tester.element(find.text('Hijama Body Map'));
    expect(ink, element.headerInk);
    await tester.pump(const Duration(seconds: 5));
  });
}
