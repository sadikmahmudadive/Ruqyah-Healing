import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/widgets/floating_nav_bar.dart';
import 'package:ruqyahhealing/screens/main_navigation_shell.dart';
import 'package:ruqyahhealing/services/app_role.dart';

void main() {
  tearDown(() => viewAsPatient.value = false);

  Future<void> open(WidgetTester tester, Stream<String> role) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: MainNavigationShell(roleStream: () => role)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('a raki gets the practitioner tabs, not the patient ones', (
    tester,
  ) async {
    await open(tester, Stream.value('raki'));
    for (final tab in ['today', 'patients', 'schedule', 'profile']) {
      expect(find.byKey(Key('nav_$tab')), findsOneWidget, reason: tab);
    }
    expect(find.text('Today'), findsOneWidget); // the selected tab's label
    // The same bar as the patient app.
    expect(find.byType(FloatingNavBar), findsOneWidget);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('every practitioner role gets them', (tester) async {
    for (final role in [
      'therapist',
      'doctor',
      'hakim',
      'physiotherapist',
      'psychiatrist',
    ]) {
      await open(tester, Stream.value(role));
      expect(
        find.byKey(const Key('nav_schedule')),
        findsOneWidget,
        reason: role,
      );
    }
  });

  testWidgets('a patient keeps the five patient tabs', (tester) async {
    await open(tester, Stream.value('patient'));
    expect(find.text('Home'), findsWidgets);
    expect(find.byKey(const Key('nav_schedule')), findsNothing);
  });

  testWidgets('a role that cannot be read falls back to the patient app', (
    tester,
  ) async {
    await open(tester, Stream<String>.error(Exception('offline')));
    expect(find.text('Home'), findsWidgets);
  });

  testWidgets('a practitioner can view as patient and come back', (
    tester,
  ) async {
    viewAsPatient.value = true;
    await open(tester, Stream.value('raki'));
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Back to practitioner view'), findsOneWidget);

    await tester.tap(find.text('Back to practitioner view'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(viewAsPatient.value, isFalse);
    expect(find.byKey(const Key('nav_schedule')), findsOneWidget);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('a patient never sees the back bar', (tester) async {
    viewAsPatient.value = true; // stale flag from an earlier session
    await open(tester, Stream.value('patient'));
    expect(find.text('Back to practitioner view'), findsNothing);
  });
}
