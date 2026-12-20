import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/hijama_body_map_screen.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

/// The closest filled box around the first [label] in [scope].
BoxDecoration _pill(WidgetTester tester, String label, {Finder? scope}) {
  final text = scope == null
      ? find.text(label).first
      : find.descendant(of: scope, matching: find.text(label)).first;
  return tester
      .widgetList<Container>(
        find.ancestor(of: text, matching: find.byType(Container)),
      )
      .map((c) => c.decoration)
      .whereType<BoxDecoration>()
      .firstWhere((d) => d.color != null && d.color != Colors.transparent);
}

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.lightTheme, home: const HijamaBodyMapScreen()),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('Front / Back switch on the map is tinted', (tester) async {
    await _open(tester);
    for (final pick in ['Back', 'Front']) {
      await tester.tap(find.text(pick).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final on = _pill(tester, pick);
      expect(on.color, AppColors.lightCardBg);
      expect((on.border as Border).top.color, AppColors.primaryGreen);
      final ink = tester.widget<Text>(find.text(pick).first).style!.color!;
      expect(ink, AppColors.primaryGreen);
      expect(_contrast(ink, on.color!), greaterThanOrEqualTo(4.5));
      // The unselected option sits on the pale green track.
      final other = pick == 'Front' ? 'Back' : 'Front';
      expect(_pill(tester, other).color, AppColors.lightContainerBg);
    }
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Front / Back in the 3D viewer is tinted', (tester) async {
    await _open(tester);
    await tester.tap(find.text('3D View'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final viewer = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_FullScreen3DAnatomyViewer',
    );
    expect(viewer, findsOneWidget);
    final on = _pill(tester, 'Front', scope: viewer);
    expect(on.color, AppColors.lightCardBg);
    final ink = tester
        .widget<Text>(
          find.descendant(of: viewer, matching: find.text('Front')).first,
        )
        .style!
        .color!;
    expect(ink, AppColors.primaryGreen);
    expect(_contrast(ink, on.color!), greaterThanOrEqualTo(4.5));
    await tester.pump(const Duration(seconds: 5));
  });
}
