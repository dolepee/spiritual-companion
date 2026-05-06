import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/timezone.dart' as tz;
import '../models/prayer_times.dart';

enum PrayerNotificationStyle {
  adhan,
  defaultTone,
  silent,
}

class ReminderDiagnostics {
  const ReminderDiagnostics({
    required this.pluginReady,
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
    required this.localTimezoneName,
    required this.pendingCount,
    required this.pendingPrayerAlertCount,
    required this.pendingQuranReminderCount,
    required this.pendingFridayReminderCount,
  });

  final bool pluginReady;
  final bool? notificationsEnabled;
  final bool? exactAlarmsAllowed;
  final String? localTimezoneName;
  final int pendingCount;
  final int pendingPrayerAlertCount;
  final int pendingQuranReminderCount;
  final int pendingFridayReminderCount;
}

class NotificationService {
  static FlutterLocalNotificationsPlugin? _plugin;
  static final StreamController<String> _notificationPayloadController =
      StreamController<String>.broadcast();
  static String? _pendingNotificationPayload;
  static String? _localTimezoneName;

  static const String postPrayerQuranPayloadPrefix = 'quran-after-prayer:';
  static const String quranReminderPayloadPrefix = 'quran-reminder:';
  static const String quranSurahPayloadPrefix = 'quran-surah:';
  static const String fridayAlKahfPayload = '${quranSurahPayloadPrefix}18';
  static const String _quranReminderChannelId = 'quran_reminders_after_prayer';

  static const Map<String, int> _prayerNotificationIds = {
    'Fajr': 1101,
    'Dhuhr': 1102,
    'Asr': 1103,
    'Maghrib': 1104,
    'Isha': 1105,
  };

  static const Map<String, int> _postPrayerQuranNotificationIds = {
    'Fajr': 2101,
    'Dhuhr': 2102,
    'Asr': 2103,
    'Maghrib': 2104,
    'Isha': 2105,
  };
  static const int _fridayReminderNotificationId = 2001;

  static const AndroidNotificationChannel _prayerDefaultChannel =
      AndroidNotificationChannel(
    'prayer_notifications_default',
    'Prayer Notifications',
    description: 'Prayer alerts with default phone tone',
    importance: Importance.high,
  );

  static const AndroidNotificationChannel _prayerAdhanChannel =
      AndroidNotificationChannel(
    'prayer_notifications_adhan',
    'Prayer Notifications (Adhan)',
    description: 'Prayer alerts with adhan sound',
    importance: Importance.max,
    sound: RawResourceAndroidNotificationSound('adhan'),
    playSound: true,
    enableVibration: true,
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );

  static const AndroidNotificationChannel _prayerSilentChannel =
      AndroidNotificationChannel(
    'prayer_notifications_silent',
    'Prayer Notifications (Silent)',
    description: 'Prayer alerts without sound',
    importance: Importance.high,
    playSound: false,
  );

  static const AndroidNotificationChannel _fridayChannel =
      AndroidNotificationChannel(
    'friday_reminders',
    'Friday Reminders',
    description: 'Weekly Friday reminders',
    importance: Importance.high,
  );

  static const AndroidNotificationChannel _quranChannel =
      AndroidNotificationChannel(
    _quranReminderChannelId,
    'Quran Reminders',
    description: 'Reminders for Quran reading',
    importance: Importance.high,
  );

  static Future<void> initialize(
    FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin, {
    bool requestPermissions = true,
    bool captureLaunchPayload = true,
  }) async {
    _plugin = flutterLocalNotificationsPlugin;
    await refreshLocalTimezone();

    const androidInitSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    final darwinInitSettings = DarwinInitializationSettings(
      requestAlertPermission: requestPermissions,
      requestBadgePermission: requestPermissions,
      requestSoundPermission: requestPermissions,
    );
    final initializationSettings = InitializationSettings(
      android: androidInitSettings,
      iOS: darwinInitSettings,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _handleNotificationResponse,
    );

    if (captureLaunchPayload) {
      final launchDetails = await flutterLocalNotificationsPlugin
          .getNotificationAppLaunchDetails();
      final launchPayload = launchDetails?.notificationResponse?.payload;
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchPayload != null &&
          launchPayload.isNotEmpty) {
        _pendingNotificationPayload = launchPayload;
      }
    }

    final androidPlugin =
        flutterLocalNotificationsPlugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    if (requestPermissions) {
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestExactAlarmsPermission();
    }
    await androidPlugin?.createNotificationChannel(_prayerDefaultChannel);
    await androidPlugin?.createNotificationChannel(_prayerAdhanChannel);
    await androidPlugin?.createNotificationChannel(_prayerSilentChannel);
    await androidPlugin?.createNotificationChannel(_fridayChannel);
    await androidPlugin?.createNotificationChannel(_quranChannel);

    if (requestPermissions) {
      await flutterLocalNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
    }
  }

  static Stream<String> get notificationPayloadStream =>
      _notificationPayloadController.stream;

  static String? takePendingNotificationPayload() {
    final payload = _pendingNotificationPayload;
    _pendingNotificationPayload = null;
    return payload;
  }

  static String? get localTimezoneName => _localTimezoneName;

  static bool isPostPrayerQuranPayload(String? payload) {
    return payload?.startsWith(postPrayerQuranPayloadPrefix) ?? false;
  }

  static bool isQuranReminderPayload(String? payload) {
    return isPostPrayerQuranPayload(payload) ||
        (payload?.startsWith(quranReminderPayloadPrefix) ?? false) ||
        (payload?.startsWith(quranSurahPayloadPrefix) ?? false);
  }

  static String? prayerNameFromPostPrayerPayload(String payload) {
    if (!isPostPrayerQuranPayload(payload)) return null;
    final prayerName = payload.substring(postPrayerQuranPayloadPrefix.length);
    return prayerName.isEmpty ? null : prayerName;
  }

  static int? pageNumberFromQuranReminderPayload(String payload) {
    if (!payload.startsWith(quranReminderPayloadPrefix)) return null;
    final pageNumber = int.tryParse(
      payload.substring(quranReminderPayloadPrefix.length),
    );
    if (pageNumber == null || pageNumber < 1) return null;
    return pageNumber;
  }

  static int? surahNumberFromQuranSurahPayload(String payload) {
    if (!payload.startsWith(quranSurahPayloadPrefix)) return null;
    final surahNumber = int.tryParse(
      payload.substring(quranSurahPayloadPrefix.length),
    );
    if (surahNumber == null || surahNumber < 1) return null;
    return surahNumber;
  }

  static Future<ReminderDiagnostics> getReminderDiagnostics() async {
    final plugin = _plugin;
    if (plugin == null) {
      return ReminderDiagnostics(
        pluginReady: false,
        notificationsEnabled: null,
        exactAlarmsAllowed: null,
        localTimezoneName: _localTimezoneName,
        pendingCount: 0,
        pendingPrayerAlertCount: 0,
        pendingQuranReminderCount: 0,
        pendingFridayReminderCount: 0,
      );
    }

    var pendingRequests = <PendingNotificationRequest>[];
    bool? notificationsEnabled;
    bool? exactAlarmsAllowed;

    try {
      pendingRequests = await plugin.pendingNotificationRequests();
    } catch (error) {
      if (kDebugMode) {
        print('Could not read pending notifications: $error');
      }
    }

    final androidPlugin = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      try {
        notificationsEnabled = await androidPlugin.areNotificationsEnabled();
      } catch (error) {
        if (kDebugMode) {
          print('Could not read notification permission state: $error');
        }
      }

      try {
        exactAlarmsAllowed =
            await androidPlugin.canScheduleExactNotifications();
      } catch (error) {
        if (kDebugMode) {
          print('Could not read exact alarm permission state: $error');
        }
      }
    }

    return ReminderDiagnostics(
      pluginReady: true,
      notificationsEnabled: notificationsEnabled,
      exactAlarmsAllowed: exactAlarmsAllowed,
      localTimezoneName: _localTimezoneName,
      pendingCount: pendingRequests.length,
      pendingPrayerAlertCount: pendingRequests
          .where((request) => _prayerNotificationIds.containsValue(request.id))
          .length,
      pendingQuranReminderCount: pendingRequests
          .where(
            (request) =>
                _postPrayerQuranNotificationIds.containsValue(request.id),
          )
          .length,
      pendingFridayReminderCount: pendingRequests
          .where((request) => request.id == _fridayReminderNotificationId)
          .length,
    );
  }

  @visibleForTesting
  static void debugHandleNotificationPayload(String payload) {
    _emitNotificationPayload(payload);
  }

  static void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    _emitNotificationPayload(payload);
  }

  static void _emitNotificationPayload(String payload) {
    if (_notificationPayloadController.hasListener) {
      _notificationPayloadController.add(payload);
      return;
    }

    _pendingNotificationPayload = payload;
  }

  static Future<void> refreshLocalTimezone() async {
    try {
      final timezoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneName));
      _localTimezoneName = timezoneName;
    } catch (error) {
      if (kDebugMode) {
        print('Could not set local timezone: $error');
      }
    }
  }

  static Future<void> showPrayerNotification(
    String prayerName, {
    PrayerNotificationStyle style = PrayerNotificationStyle.defaultTone,
  }) async {
    final plugin = _plugin;
    if (plugin == null) return;

    final notificationId = _prayerNotificationIds[prayerName] ??
        (prayerName.hashCode.abs() % 100000);

    await plugin.show(
      notificationId,
      'Time for $prayerName',
      'It is time for $prayerName prayer. May Allah accept your prayers.',
      _buildPrayerNotificationDetails(style),
    );
  }

  static Future<void> schedulePrayerNotifications({
    required List<PrayerTimeInfo> prayerTimes,
    required Map<String, bool> enabledPrayers,
    PrayerNotificationStyle style = PrayerNotificationStyle.defaultTone,
  }) async {
    final plugin = _plugin;
    if (plugin == null) return;

    await cancelPrayerNotifications();
    final now = tz.TZDateTime.now(tz.local);

    for (final prayerInfo in prayerTimes) {
      if (!(enabledPrayers[prayerInfo.name] ?? true)) {
        continue;
      }

      var scheduleTime = tz.TZDateTime.from(prayerInfo.time, tz.local);
      if (scheduleTime.isBefore(now)) {
        scheduleTime = scheduleTime.add(const Duration(days: 1));
      }

      final notificationId = _prayerNotificationIds[prayerInfo.name] ??
          (prayerInfo.name.hashCode.abs() % 100000);

      await plugin.zonedSchedule(
        notificationId,
        'Time for ${prayerInfo.name}',
        'It is time for ${prayerInfo.name} prayer.',
        scheduleTime,
        _buildPrayerNotificationDetails(style),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'prayer:${prayerInfo.name}',
      );
    }
  }

  static Future<void> cancelPrayerNotifications() async {
    final plugin = _plugin;
    if (plugin == null) return;

    for (final notificationId in _prayerNotificationIds.values) {
      await plugin.cancel(notificationId);
    }
  }

  static Future<void> schedulePostPrayerQuranReminders({
    required List<PrayerTimeInfo> prayerTimes,
    Duration delay = const Duration(minutes: 5),
  }) async {
    final plugin = _plugin;
    if (plugin == null) return;

    await cancelPostPrayerQuranReminders();
    final now = DateTime.now();

    for (final prayerInfo in prayerTimes) {
      final reminderTime = nextPostPrayerQuranReminderTime(
        prayerInfo.time,
        delay: delay,
        now: now,
      );
      final scheduleTime = tz.TZDateTime.from(reminderTime, tz.local);

      final notificationId = _postPrayerQuranNotificationIds[prayerInfo.name] ??
          (2100 + prayerInfo.name.hashCode.abs() % 1000);

      try {
        await _schedulePostPrayerQuranReminder(
          plugin: plugin,
          notificationId: notificationId,
          prayerName: prayerInfo.name,
          scheduleTime: scheduleTime,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
      } catch (error) {
        try {
          await _schedulePostPrayerQuranReminder(
            plugin: plugin,
            notificationId: notificationId,
            prayerName: prayerInfo.name,
            scheduleTime: scheduleTime,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        } catch (fallbackError) {
          if (kDebugMode) {
            print(
              'Could not schedule Quran reminder for ${prayerInfo.name}: '
              '$error; fallback failed: $fallbackError',
            );
          }
        }
      }
    }
  }

  static Future<void> _schedulePostPrayerQuranReminder({
    required FlutterLocalNotificationsPlugin plugin,
    required int notificationId,
    required String prayerName,
    required tz.TZDateTime scheduleTime,
    required AndroidScheduleMode androidScheduleMode,
  }) async {
    await plugin.zonedSchedule(
      notificationId,
      'Quran after $prayerName',
      'Read one page now and continue from your saved place.',
      scheduleTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _quranReminderChannelId,
          'Quran Reminders',
          channelDescription: 'Reminders for Quran reading',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentSound: true,
        ),
      ),
      androidScheduleMode: androidScheduleMode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
      payload: 'quran-after-prayer:$prayerName',
    );
  }

  static DateTime nextPostPrayerQuranReminderTime(
    DateTime prayerTime, {
    Duration delay = const Duration(minutes: 5),
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    var reminderTime = prayerTime.add(delay);
    while (!reminderTime.isAfter(reference)) {
      reminderTime = reminderTime.add(const Duration(days: 1));
    }
    return reminderTime;
  }

  static Future<void> cancelPostPrayerQuranReminders() async {
    final plugin = _plugin;
    if (plugin == null) return;

    for (final notificationId in _postPrayerQuranNotificationIds.values) {
      await plugin.cancel(notificationId);
    }
  }

  static Future<void> scheduleFridayReminders() async {
    final plugin = _plugin;
    if (plugin == null) return;

    final now = DateTime.now();
    var friday = now;
    while (friday.weekday != DateTime.friday) {
      friday = friday.add(const Duration(days: 1));
    }

    final fridayMorning = DateTime(friday.year, friday.month, friday.day, 8);

    await plugin.zonedSchedule(
      _fridayReminderNotificationId,
      'Friday Reminders',
      'Remember Ghusl, Surah Al-Kahf, and Salawat on the Prophet',
      tz.TZDateTime.from(fridayMorning, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'friday_reminders',
          'Friday Reminders',
          channelDescription: 'Weekly Friday reminders',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      payload: fridayAlKahfPayload,
    );
  }

  static Future<void> showQuranReminder(
    int pageNumber, {
    String? prayerName,
  }) async {
    final plugin = _plugin;
    if (plugin == null) return;

    await plugin.show(
      2002,
      prayerName == null ? 'Continue Reading Quran' : 'Quran after $prayerName',
      'Read one page from page $pageNumber of the Holy Quran.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _quranReminderChannelId,
          'Quran Reminders',
          channelDescription: 'Reminders for Quran reading',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: 'quran-reminder:$pageNumber',
    );
  }

  static NotificationDetails _buildPrayerNotificationDetails(
    PrayerNotificationStyle style,
  ) {
    switch (style) {
      case PrayerNotificationStyle.adhan:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'prayer_notifications_adhan',
            'Prayer Notifications (Adhan)',
            channelDescription: 'Prayer alerts with adhan sound',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            sound: RawResourceAndroidNotificationSound('adhan'),
            playSound: true,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
          iOS: DarwinNotificationDetails(
            presentSound: true,
          ),
        );
      case PrayerNotificationStyle.silent:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'prayer_notifications_silent',
            'Prayer Notifications (Silent)',
            channelDescription: 'Prayer alerts without sound',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            playSound: false,
          ),
          iOS: DarwinNotificationDetails(
            presentSound: false,
          ),
        );
      case PrayerNotificationStyle.defaultTone:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'prayer_notifications_default',
            'Prayer Notifications',
            channelDescription: 'Prayer alerts with default phone tone',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentSound: true,
          ),
        );
    }
  }
}
