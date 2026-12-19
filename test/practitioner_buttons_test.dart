import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/practitioner/listing_setup_screen.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

import 'support/fake_practitioner.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  testWidgets('the Save button is readable in dark mode', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: ListingSetupScreen(
          uid: 'p1',
          role: 'raki',
          name: 'Ustadh Karim',
          repository: FakeListings(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('save_listing'));
    final fill = tester
        .widget<Material>(
          find.descendant(of: button, matching: find.byType(Material)),
        )
        .color!;
    final label = tester
        .renderObject<RenderParagraph>(
          find.descendant(of: button, matching: find.byType(RichText)),
        )
        .text
        .style!
        .color!;
    expect(_contrast(label, fill), greaterThanOrEqualTo(4.5));
    // The button itself stands out from the page behind it.
    expect(_contrast(fill, AppColors.darkBackground), greaterThanOrEqualTo(3));
  });
}
