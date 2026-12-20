import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/acupuncture_point_map_screen.dart';
import 'package:ruqyahhealing/screens/ai_symptom_guide_screen.dart';
import 'package:ruqyahhealing/screens/therapist_marketplace_screen.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:ruqyahhealing/widgets/modern_card.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

ThemeData _theme(bool dark) => dark ? AppTheme.darkTheme : AppTheme.lightTheme;

/// On a card-coloured track, light mode needs the deeper tint to show.
Color _onCard(bool dark) =>
    dark ? AppColors.lightCardBg : AppColors.lightContainerBg;

Future<void> _pump(WidgetTester tester, bool dark, Widget home) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: _theme(dark), home: home));
  await tester.pump(const Duration(seconds: 1));
}

BoxDecoration _box(WidgetTester tester, String label) =>
    tester
            .widget<AnimatedContainer>(
              find
                  .ancestor(
                    of: find.text(label).first,
                    matching: find.byType(AnimatedContainer),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

void _expectSelected(WidgetTester tester, String label, Color fill) {
  final d = _box(tester, label);
  expect(d.color, fill);
  expect((d.border as Border).top.color, AppColors.primaryGreen);
  final ink = tester.widget<Text>(find.text(label).first).style!.color!;
  expect(ink, AppColors.primaryGreen);
  expect(_contrast(ink, fill), greaterThanOrEqualTo(4.5));
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testWidgets('AI Symptom Guide experience chip ($mode)', (tester) async {
      await _pump(tester, dark, const AISymptomGuideScreen());
      await tester.tap(find.text('Fear').first);
      await tester.pump(const Duration(milliseconds: 400));
      _expectSelected(tester, 'Fear', AppColors.lightCardBg);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Acupuncture layer switch ($mode)', (tester) async {
      await _pump(tester, dark, const AcupuncturePointMapScreen());
      _expectSelected(tester, 'Surface Body', _onCard(dark));
      final icon = tester.widget<Icon>(
        find.byIcon(Icons.person_outline_rounded).first,
      );
      expect(icon.color, AppColors.primaryGreen);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('Find a Practitioner List / Map switch ($mode)', (
      tester,
    ) async {
      await _pump(tester, dark, const TherapistMarketplaceScreen.doctors());
      _expectSelected(tester, 'List', _onCard(dark));
      // The track itself is a card, not white.
      final track = tester
          .widgetList<Container>(
            find.ancestor(
              of: find.text('List'),
              matching: find.byType(Container),
            ),
          )
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .where((d) => d.color != null && d.color != _onCard(dark))
          .first;
      expect(track.color, dark ? AppColors.darkCardBg : AppColors.lightCardBg);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('shared ModernChip ($mode)', (tester) async {
      await _pump(
        tester,
        dark,
        const Scaffold(
          body: Row(
            children: [
              ModernChip(label: 'On', selected: true),
              ModernChip(label: 'Off'),
            ],
          ),
        ),
      );
      _expectSelected(tester, 'On', AppColors.lightCardBg);
      expect(
        _box(tester, 'Off').color,
        dark ? AppColors.darkCardBg : AppColors.lightCardBg,
      );
    });

    testWidgets('app chip theme tints selected chips ($mode)', (tester) async {
      await _pump(
        tester,
        dark,
        Scaffold(
          body: Row(
            children: [
              ChoiceChip(
                label: const Text('Picked'),
                selected: true,
                onSelected: (_) {},
              ),
              FilterChip(
                label: const Text('Other'),
                selected: false,
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      );
      final chip = _theme(dark).chipTheme;
      const on = {WidgetState.selected};
      expect(chip.color!.resolve(on), _onCard(dark));
      expect(
        chip.color!.resolve({}),
        dark ? AppColors.darkCardBg : AppColors.lightCardBg,
      );
      final side = chip.side! as WidgetStateBorderSide;
      expect(side.resolve(on)!.color, AppColors.primaryGreen);
      expect(chip.checkmarkColor, AppColors.primaryGreen);
      // The colour actually drawn for each label.
      Color drawn(String t) {
        Color? c;
        tester.renderObject<RenderParagraph>(find.text(t)).text.visitChildren((
          span,
        ) {
          c ??= span.style?.color;
          return true;
        });
        return c ??
            tester
                .renderObject<RenderParagraph>(find.text(t))
                .text
                .style!
                .color!;
      }

      expect(drawn('Picked'), AppColors.primaryGreen);
      expect(
        drawn('Other'),
        dark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      );
    });
  }
}
