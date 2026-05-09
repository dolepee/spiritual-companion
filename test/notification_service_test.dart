import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spiritual_companion/services/notification_service.dart';

void main() {
  group('NotificationService Quran reminders', () {
    test('Android manifest declares scheduled notification receivers', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(
        manifest,
        contains(
          'com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver',
        ),
      );
      expect(
        manifest,
        contains(
          'com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver',
        ),
      );
      expect(manifest, contains('android.intent.action.MY_PACKAGE_REPLACED'));
    });

    test('schedules the next day when the post-prayer time already passed', () {
      final prayerTime = DateTime(2026, 5, 5, 19, 10);
      final now = DateTime(2026, 5, 5, 21, 30);

      final reminderTime = NotificationService.nextPostPrayerQuranReminderTime(
        prayerTime,
        now: now,
      );

      expect(reminderTime, DateTime(2026, 5, 6, 19, 15));
    });

    test('keeps a same-day reminder when it is still ahead', () {
      final prayerTime = DateTime(2026, 5, 5, 15, 45);
      final now = DateTime(2026, 5, 5, 15, 20);

      final reminderTime = NotificationService.nextPostPrayerQuranReminderTime(
        prayerTime,
        now: now,
      );

      expect(reminderTime, DateTime(2026, 5, 5, 15, 50));
    });

    test('parses Quran page and Friday Al-Kahf reminder payloads', () {
      expect(
        NotificationService.pageNumberFromQuranReminderPayload(
          'quran-reminder:293',
        ),
        293,
      );
      expect(
        NotificationService.surahNumberFromQuranSurahPayload(
          NotificationService.fridayAlKahfPayload,
        ),
        18,
      );
      expect(
        NotificationService.isQuranReminderPayload(
          NotificationService.fridayAlKahfPayload,
        ),
        isTrue,
      );
    });
  });

  group('NotificationService diagnostics', () {
    test('reports plugin as unavailable before notification initialization',
        () async {
      final diagnostics = await NotificationService.getReminderDiagnostics();

      expect(diagnostics.pluginReady, isFalse);
      expect(diagnostics.notificationsEnabled, isNull);
      expect(diagnostics.exactAlarmsAllowed, isNull);
      expect(diagnostics.pendingCount, 0);
    });
  });
}
