import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/widgets/emergency_choice_sheet.dart';

void main() {
  Future<void> open(
    WidgetTester tester, {
    String phone = '',
    Future<bool> Function(Uri)? launcher,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showEmergencyChoice(
              context,
              helpCenterPhone: phone,
              launcher: launcher ?? (_) async => true,
            ),
            child: const Text('sos'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('sos'));
    await tester.pumpAndSettle();
  }

  testWidgets('asks before doing anything', (tester) async {
    final calls = <Uri>[];
    await open(tester, phone: '+100', launcher: (u) async {
      calls.add(u);
      return true;
    });
    expect(find.text('Call Help Center'), findsOneWidget);
    expect(find.text('Emergency Ruqyah'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('call option dials the help center', (tester) async {
    final calls = <Uri>[];
    await open(tester, phone: '+100', launcher: (u) async {
      calls.add(u);
      return true;
    });
    await tester.tap(find.text('Call Help Center'));
    await tester.pumpAndSettle();
    expect(calls, [Uri(scheme: 'tel', path: '+100')]);
  });

  testWidgets('says so when no number is set', (tester) async {
    var called = false;
    await open(tester, launcher: (_) async => called = true);
    await tester.tap(find.text('Call Help Center'));
    await tester.pumpAndSettle();
    expect(find.text('The help center number is not available yet.'),
        findsOneWidget);
    expect(called, isFalse);
  });

  testWidgets('shows the number if the call cannot start', (tester) async {
    await open(tester,
        phone: '+100', launcher: (_) async => throw Exception('no dialer'));
    await tester.tap(find.text('Call Help Center'));
    await tester.pumpAndSettle();
    expect(find.textContaining('+100'), findsOneWidget);
  });
}
