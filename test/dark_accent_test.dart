import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/tabs/bookings_tab.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  testWidgets('green icons stay readable on dark cards', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.darkTheme, home: const BookingsTab()),
    );
    await tester.pump(const Duration(seconds: 2));
    final info = tester.widget<Icon>(find.byIcon(Icons.info_outline_rounded));
    expect(
      _contrast(info.color!, AppColors.darkCardBg),
      greaterThanOrEqualTo(4.5),
    );
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('in light mode they keep the brand green', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const BookingsTab()),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(
      tester.widget<Icon>(find.byIcon(Icons.info_outline_rounded)).color,
      AppColors.primaryGreen,
    );
    await tester.pump(const Duration(seconds: 5));
  });
}
