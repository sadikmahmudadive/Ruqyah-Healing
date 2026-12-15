import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:ruqyahhealing/widgets/animations/press.dart';
import 'package:ruqyahhealing/widgets/modern_card.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: AppTheme.lightTheme,
    home: Scaffold(body: Center(child: child)),
  );

  /// The wash and shrink PressScale applies to its subtree.
  (double scale, double wash) feedback(WidgetTester tester) {
    final inPress = find.descendant(
      of: find.byType(PressScale),
      matching: find.byType(ScaleTransition),
    );
    final scale = tester.widget<ScaleTransition>(inPress.first).scale.value;
    final fades = find.descendant(
      of: find.byType(PressScale),
      matching: find.byType(FadeTransition),
    );
    var wash = 0.0;
    for (final e in fades.evaluate()) {
      final w = e.widget as FadeTransition;
      if (w.child is DecoratedBox) wash = w.opacity.value;
    }
    return (scale, wash);
  }

  testWidgets('a service tile shrinks and washes while pressed, then clears', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        ModernCard(
          pressedScale: 0.96,
          pressWash: true,
          onTap: () => taps++,
          child: const SizedBox(width: 160, height: 100),
        ),
      ),
    );

    final rest = feedback(tester);
    expect(rest.$1, 1.0);
    expect(rest.$2, 0.0);

    final g = await tester.startGesture(
      tester.getCenter(find.byType(ModernCard)),
    );
    // The press registers after a short delay; give its animation frames.
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 300));
    final down = feedback(tester);
    expect(down.$1, closeTo(0.96, 0.005));
    expect(down.$2, closeTo(1.0, 0.01));

    await g.up();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 400));
    final up = feedback(tester);
    expect(up.$1, closeTo(1.0, 0.005));
    expect(up.$2, closeTo(0.0, 0.01));
    expect(taps, 1);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a plain ModernCard has no wash', (tester) async {
    await tester.pumpWidget(
      host(
        ModernCard(
          onTap: () {},
          child: const SizedBox(width: 160, height: 100),
        ),
      ),
    );
    final g = await tester.startGesture(
      tester.getCenter(find.byType(ModernCard)),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 300));
    expect(feedback(tester).$2, 0.0);
    await g.up();
    await tester.pumpWidget(const SizedBox());
  });
}
