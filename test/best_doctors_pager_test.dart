import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/screens/tabs/home_tab.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const HomeTab()),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 1400));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 50));
    tester.takeException();
  }

  /// Advances time in small steps so timers fire and the animations they start
  /// get frames to run (one big pump would skip the animation).
  Future<void> elapse(WidgetTester tester, Duration d) async {
    var left = d.inMilliseconds;
    while (left > 0) {
      final step = left < 100 ? left : 100;
      await tester.pump(Duration(milliseconds: step));
      left -= step;
    }
  }

  /// True when [name] is the card currently filling the pager.
  bool onScreen(WidgetTester tester, String name) {
    final f = find.text(name);
    if (f.evaluate().isEmpty) return false;
    final x = tester.getTopLeft(f.first).dx;
    return x >= 0 && x < 300;
  }

  testWidgets('Best Doctors shows one card and moves on every 5 seconds', (
    tester,
  ) async {
    await open(tester);
    expect(onScreen(tester, 'Dr. Salma Rahman'), isTrue);

    // The pager's timer started when the screen first built, 2s ago.
    await elapse(tester, const Duration(seconds: 2));
    expect(onScreen(tester, 'Dr. Salma Rahman'), isTrue, reason: 'not yet');

    await elapse(tester, const Duration(seconds: 1, milliseconds: 600));
    expect(onScreen(tester, 'Dr. Abdullah Karim'), isTrue);
    expect(onScreen(tester, 'Dr. Salma Rahman'), isFalse);

    await elapse(tester, const Duration(seconds: 5, milliseconds: 600));
    expect(onScreen(tester, 'Dr. Nusrat Jahan'), isTrue);

    // After the last card it wraps back to the first.
    await elapse(tester, const Duration(seconds: 5, milliseconds: 700));
    expect(onScreen(tester, 'Dr. Salma Rahman'), isTrue);
    await close(tester);
  });

  testWidgets('Best Doctors can be swiped, and a touch resets the timer', (
    tester,
  ) async {
    await open(tester);
    expect(onScreen(tester, 'Dr. Salma Rahman'), isTrue);

    await elapse(tester, const Duration(seconds: 1));
    await tester.drag(find.text('Dr. Salma Rahman'), const Offset(-300, 0));
    await elapse(tester, const Duration(milliseconds: 600));
    expect(onScreen(tester, 'Dr. Abdullah Karim'), isTrue);

    // 3s after the swipe the auto-advance has not fired again: the timer
    // restarted when the finger lifted.
    await elapse(tester, const Duration(seconds: 3));
    expect(onScreen(tester, 'Dr. Abdullah Karim'), isTrue);

    // Swipe back.
    await tester.drag(find.text('Dr. Abdullah Karim'), const Offset(300, 0));
    await elapse(tester, const Duration(milliseconds: 600));
    expect(onScreen(tester, 'Dr. Salma Rahman'), isTrue);
    await close(tester);
  });

  testWidgets('Best Doctors does not auto-advance with reduced motion', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const HomeTab(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 1400));

    await elapse(tester, const Duration(seconds: 11));
    expect(onScreen(tester, 'Dr. Salma Rahman'), isTrue);
    await close(tester);
  });
}
