import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/services/adhkar_reminder_service.dart';
import 'package:ruqyahhealing/services/notification_prefs.dart';
import 'package:ruqyahhealing/widgets/adhkar_reminder_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('next reminder is today until the time passes', () {
    DateTime next(DateTime now) => AdhkarReminderService.nextAt(20 * 60, now);
    expect(next(DateTime(2026, 12, 31, 19, 59)), DateTime(2026, 12, 31, 20));
    expect(next(DateTime(2026, 12, 31, 20)), DateTime(2027, 1, 1, 20));
  });

  testWidgets('switching the reminder off is shown and saved', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AdhkarReminderCard())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evening adhkar reminder'));
    await tester.pumpAndSettle();
    expect(find.text('8:00 PM'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('Off'), findsOneWidget);
    expect(NotificationPrefs.instance.adhkarEnabled, isFalse);
    final saved = await SharedPreferences.getInstance();
    expect(saved.getBool('notif_adhkar'), isFalse);
  });
}
