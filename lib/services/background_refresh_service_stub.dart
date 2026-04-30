class BackgroundRefreshService {
  static const String uniqueTaskName =
      'spiritual_companion_background_prayer_refresh';
  static const String taskName = 'refresh-prayer-and-quran-reminders';
  static const Duration periodicRefreshFrequency = Duration(hours: 2);

  static bool get isSupportedPlatform => false;

  static Future<void> initialize() async {}
}
