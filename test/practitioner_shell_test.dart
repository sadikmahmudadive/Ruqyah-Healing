import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
    for (final icon in [
      Icons.today_rounded,
      Icons.groups_rounded,
      Icons.event_note_rounded,
      Icons.person_rounded,
    ]) {
      expect(find.byIcon(icon), findsOneWidget, reason: '$icon');
    }
    expect(find.text('Today'), findsOneWidget); // the selected tab's label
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
      expect(find.byIcon(Icons.event_note_rounded), findsOneWidget, reason: role);
    }
  });

  testWidgets('a patient keeps the five patient tabs', (tester) async {
    await open(tester, Stream.value('patient'));
    expect(find.text('Home'), findsWidgets);
    expect(find.byIcon(Icons.event_note_rounded), findsNothing);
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
    expect(find.byIcon(Icons.event_note_rounded), findsOneWidget);
    expect(find.text('Home'), findsNothing);
  });

  testWidgets('a patient never sees the back bar', (tester) async {
    viewAsPatient.value = true; // stale flag from an earlier session
    await open(tester, Stream.value('patient'));
    expect(find.text('Back to practitioner view'), findsNothing);
  });
}
