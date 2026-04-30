import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'notification_service.dart';
import 'prayer_service.dart';

class BackgroundRefreshService {
  static const String uniqueTaskName =
      'spiritual_companion_background_prayer_refresh';
  static const String taskName = 'refresh-prayer-and-quran-reminders';
  static const Duration periodicRefreshFrequency = Duration(hours: 2);

  static bool get isSupportedPlatform => Platform.isAndroid || Platform.isIOS;

  static Future<void> initialize() async {
    if (!isSupportedPlatform) return;

    await Workmanager().initialize(backgroundPrayerRefreshDispatcher);
    await Workmanager().registerPeriodicTask(
      uniqueTaskName,
      taskName,
      frequency: periodicRefreshFrequency,
      constraints: Constraints(
        networkType: NetworkType.notRequired,
        requiresBatteryNotLow: false,
      ),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
    );
  }
}

@pragma('vm:entry-point')
void backgroundPrayerRefreshDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    final shouldRefresh = taskName == BackgroundRefreshService.taskName ||
        taskName == Workmanager.iOSBackgroundTask;

    if (!shouldRefresh) return true;

    try {
      WidgetsFlutterBinding.ensureInitialized();
      DartPluginRegistrant.ensureInitialized();
      tz.initializeTimeZones();

      await NotificationService.initialize(
        FlutterLocalNotificationsPlugin(),
        requestPermissions: false,
        captureLaunchPayload: false,
      );
      await PrayerService.refreshForBackgroundTask();
      return true;
    } catch (error, stackTrace) {
      if (kDebugMode) {
        print('Background prayer refresh failed: $error');
        print(stackTrace);
      }
      return false;
    }
  });
}
