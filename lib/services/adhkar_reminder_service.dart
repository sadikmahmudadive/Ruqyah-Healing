import 'package:timezone/timezone.dart' as tz;

import 'notification_prefs.dart';
import 'notification_service.dart';

/// The daily evening adhkar reminder.
class AdhkarReminderService {
  AdhkarReminderService._();

  /// Prayer alerts use 1-8, appointment reminders 1000 and up.
  static const notificationId = 9;

  /// The next time the clock reads [minute] (minutes after midnight).
  static DateTime nextAt(int minute, DateTime now) {
    DateTime on(int day) =>
        DateTime(now.year, now.month, day, minute ~/ 60, minute % 60);
    final today = on(now.day);
    return today.isAfter(now) ? today : on(now.day + 1);
  }

  /// Makes the scheduled notification match the saved settings.
  static Future<void> sync() async {
    final prefs = NotificationPrefs.instance;
    if (!prefs.adhkarEnabled || !await NotificationService.areEnabled()) {
      await NotificationService.cancel(notificationId);
      return;
    }
    await NotificationService.schedule(
      id: notificationId,
      title: 'Evening adhkar',
      body: 'Take a few minutes for your evening adhkar.',
      // The phone's own clock, whichever city prayer times are set to.
      when: tz.TZDateTime.from(
        nextAt(prefs.adhkarMinute, DateTime.now()),
        tz.local,
      ),
      channel: AppNotificationChannel.reminders,
      payload: 'adhkar',
      repeatDaily: true,
    );
  }
}
