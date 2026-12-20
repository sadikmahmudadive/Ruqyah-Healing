import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/admin/admin_repository.dart';
import 'package:ruqyahhealing/admin/admin_resources.dart';
import 'package:ruqyahhealing/screens/admin/admin_edit_screen.dart';
import 'package:ruqyahhealing/screens/admin/admin_list_screen.dart';
import 'package:ruqyahhealing/screens/practitioner/practitioner_ui.dart';
import 'package:ruqyahhealing/screens/practitioner/weekly_hours_editor.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

class _Repo implements AdminRepository {
  @override
  Future<int> count(String c) async => 0;
  @override
  Future<List<AdminDoc>> list(String c, {int limit = 300}) async => const [];
  @override
  Future<void> update(String c, String id, Map<String, dynamic> d) async {}
  @override
  Future<String> create(String c, Map<String, dynamic> d) async => 'x';
  @override
  Future<void> delete(String c, String id) async {}
}

Future<void> _pump(WidgetTester tester, bool dark, Widget home) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      home: home,
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

/// The decoration a field is drawn with, after its theme fills the gaps.
InputDecoration _field(WidgetTester tester, Finder field) {
  final decorator = find.descendant(
    of: field,
    matching: find.byType(InputDecorator),
  );
  final el = tester.element(decorator);
  return tester
      .widget<InputDecorator>(decorator)
      .decoration
      .applyDefaults(Theme.of(el).inputDecorationTheme);
}

void main() {
  final lessons = kAdminResources.firstWhere((r) => r.key == 'lessons');

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    final card = dark ? AppColors.darkCardBg : AppColors.lightCardBg;

    testWidgets('weekly hours: an open hour is tinted ($mode)', (tester) async {
      await _pump(
        tester,
        dark,
        Scaffold(
          body: SingleChildScrollView(
            child: WeeklyHoursEditor(
              value: const {
                'Mon': ['9:00 AM'],
              },
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final box = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(const Key('slot_Mon_9:00 AM')),
          matching: find.byType(AnimatedContainer),
        ),
      );
      final d = box.decoration as BoxDecoration;
      final fill = dark ? AppColors.lightCardBg : AppColors.lightContainerBg;
      expect(d.color, fill);
      expect((d.border as Border).top.color, AppColors.primaryGreen);
      final ink = tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('slot_Mon_9:00 AM')),
              matching: find.byType(Text),
            ),
          )
          .style!
          .color!;
      expect(ink, AppColors.primaryGreen);
      expect(_contrast(ink, fill), greaterThanOrEqualTo(4.5));
    });

    testWidgets('patient avatars use the green panel tint ($mode)', (
      tester,
    ) async {
      await _pump(tester, dark, const Scaffold(body: PersonAvatar('Amina')));
      final d =
          tester
                  .widget<Container>(
                    find.ancestor(
                      of: find.text('A'),
                      matching: find.byType(Container),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      final panel = dark
          ? AppColors.darkContainerBg
          : AppColors.lightContainerBg;
      expect(d.color, panel);
      final ink = tester.widget<Text>(find.text('A')).style!.color!;
      expect(_contrast(ink, panel), greaterThanOrEqualTo(4.5));
    });

    testWidgets('admin form fields are filled cards ($mode)', (tester) async {
      await _pump(
        tester,
        dark,
        AdminEditScreen(resource: lessons, repository: _Repo()),
      );
      final fields = find.byType(TextField);
      expect(fields, findsWidgets);
      for (final el in fields.evaluate()) {
        final d = _field(tester, find.byElementPredicate((e) => e == el));
        expect(d.filled, isTrue);
        expect(d.fillColor, card);
      }
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('admin list search and add button ($mode)', (tester) async {
      await _pump(
        tester,
        dark,
        AdminListScreen(resource: lessons, repository: _Repo()),
      );
      final d = _field(tester, find.byType(TextField));
      expect(d.filled, isTrue);
      expect(d.fillColor, card);
      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.elevation, lessThanOrEqualTo(2));
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
