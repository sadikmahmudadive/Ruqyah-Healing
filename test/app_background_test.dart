import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/tabs/services_tab.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';
import 'package:ruqyahhealing/widgets/app_background.dart';

void main() {
  tearDown(() => backgroundFade.value = (0.0, true));
  Future<List<Color>> backgroundOf(WidgetTester tester, ThemeData theme) async {
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: const ServicesTab()),
    );
    await tester.pump(const Duration(seconds: 2));
    final box = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('app_background')),
    );
    return ((box.decoration as BoxDecoration).gradient as LinearGradient)
        .colors;
  }

  testWidgets('light mode fades from olive to pale green', (tester) async {
    final colors = await backgroundOf(tester, AppTheme.lightTheme);
    expect(colors.first, const Color(0xFF3D4B3F));
    expect(colors.last, const Color(0xFFEBFFD4));
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, Colors.transparent);
  });

  testWidgets('dark mode fades from moss to near black', (tester) async {
    final colors = await backgroundOf(tester, AppTheme.darkTheme);
    expect(colors.first, const Color(0xFF3E4E40));
    expect(colors.last, const Color(0xFF151916));
  });

  testWidgets('scrolling fades the band to the flat colour, and the title turns dark', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: BackgroundFadeScope.wrap,
        home: const ServicesTab(),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    Color title() => tester
        .widget<Text>(find.text('SERVICES'))
        .style!
        .color!;
    expect(title(), Colors.white);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final box = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('app_background')),
    );
    final colors =
        ((box.decoration as BoxDecoration).gradient as LinearGradient).colors;
    expect(colors.first, const Color(0xFFEBFFD4));
    expect(title(), AppColors.lightTextPrimary);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('in dark mode the band fades too and the title stays white', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        builder: BackgroundFadeScope.wrap,
        home: const ServicesTab(),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final box = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('app_background')),
    );
    final colors =
        ((box.decoration as BoxDecoration).gradient as LinearGradient).colors;
    expect(colors.first, const Color(0xFF151916));
    expect(tester.widget<Text>(find.text('SERVICES')).style!.color, Colors.white);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('jumping back to the top brings the band back gradually', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: BackgroundFadeScope.wrap,
        home: const ServicesTab(),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    Color top() => (((tester
                .widget<DecoratedBox>(find.byKey(const ValueKey('app_background')))
                .decoration as BoxDecoration)
            .gradient as LinearGradient)
        .colors
        .first);

    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    scroll.position.jumpTo(400);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(top(), const Color(0xFFEBFFD4));

    scroll.position.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    // Partway back: neither the flat colour nor the full band yet.
    expect(top(), isNot(const Color(0xFFEBFFD4)));
    expect(top(), isNot(const Color(0xFF3D4B3F)));

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(top(), const Color(0xFF3D4B3F));
    await tester.pump(const Duration(seconds: 5));
  });
}
