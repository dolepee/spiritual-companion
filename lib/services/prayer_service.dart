import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/prayer_times.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';

enum AdhanAlertMode {
  fullAdhan,
  notificationOnly,
  silent,
}

enum AsrCalculation {
  standard,
  hanafi,
}

class AdhanAlertOption {
  final AdhanAlertMode mode;
  final String title;
  final String subtitle;

  const AdhanAlertOption({
    required this.mode,
    required this.title,
    required this.subtitle,
  });
}

class AsrCalculationOption {
  final AsrCalculation calculation;
  final String title;
  final String subtitle;

  const AsrCalculationOption({
    required this.calculation,
    required this.title,
    required this.subtitle,
  });
}

class PrayerService {
  static const List<String> prayerNames = <String>[
    'Fajr',
    'Dhuhr',
    'Asr',
    'Maghrib',
    'Isha',
  ];
  static const int maxPrayerAdjustmentMinutes = 30;

  static AudioPlayer? _audioPlayer;
  static PrayerTimesData? _currentPrayerTimes;
  static Timer? _prayerCheckTimer;
  static String? _lastNotifiedPrayer;
  static bool _adhanAlertsEnabled = true;
  static AdhanAlertMode _adhanMode = AdhanAlertMode.fullAdhan;
  static AsrCalculation _asrCalculation = AsrCalculation.standard;
  static final Map<String, bool> _enabledPrayerAlerts = {
    'Fajr': true,
    'Dhuhr': true,
    'Asr': true,
    'Maghrib': true,
    'Isha': true,
  };
  static final Map<String, int> _prayerAdjustments = {
    for (final prayerName in prayerNames) prayerName: 0,
  };

  static const String _adhanAlertsEnabledKey = 'adhan_alerts_enabled';
  static const String _adhanModeKey = 'adhan_alert_mode';
  static const String _asrCalculationKey = 'asr_calculation';
  static const String _prayerToggleKeyPrefix = 'prayer_toggle_';
  static const String _prayerAdjustmentKeyPrefix = 'prayer_adjustment_';

  @visibleForTesting
  static const String prayerAdjustmentPreferencePrefix =
      _prayerAdjustmentKeyPrefix;

  static const List<AdhanAlertOption> adhanAlertOptions = [
    AdhanAlertOption(
      mode: AdhanAlertMode.fullAdhan,
      title: 'Full Adhan',
      subtitle: 'Play adhan sound at prayer time',
    ),
    AdhanAlertOption(
      mode: AdhanAlertMode.notificationOnly,
      title: 'Notification Tone',
      subtitle: 'Use phone notification tone only',
    ),
    AdhanAlertOption(
      mode: AdhanAlertMode.silent,
      title: 'Silent',
      subtitle: 'Show prayer alert without sound',
    ),
  ];

  static const List<AsrCalculationOption> asrCalculationOptions = [
    AsrCalculationOption(
      calculation: AsrCalculation.standard,
      title: 'Standard',
      subtitle:
          'Uses the common shadow-length method used by Shafi, Maliki, and Hanbali calendars.',
    ),
    AsrCalculationOption(
      calculation: AsrCalculation.hanafi,
      title: 'Hanafi',
      subtitle: 'Uses the later Hanafi Asr time.',
    ),
  ];

  static PrayerTimesData? get currentPrayerTimes => _currentPrayerTimes;
  static bool get adhanAlertsEnabled => _adhanAlertsEnabled;
  static AdhanAlertMode get adhanMode => _adhanMode;
  static AsrCalculation get asrCalculation => _asrCalculation;
  static Map<String, bool> get enabledPrayerAlerts =>
      Map<String, bool>.from(_enabledPrayerAlerts);
  static Map<String, int> get prayerAdjustments =>
      Map<String, int>.from(_prayerAdjustments);

  static Future<void> initialize() async {
    _audioPlayer = AudioPlayer();
    await _loadSettings();
    await calculatePrayerTimes();
    _startPrayerMonitoring();
  }

  static Future<void> calculatePrayerTimes({
    bool requestPermission = true,
    bool highAccuracyLocation = true,
    bool allowLocationLookup = true,
  }) async {
    if (LocationService.coordinates == null && allowLocationLookup) {
      await LocationService.getCurrentLocation(
        requestPermission: requestPermission,
        highAccuracy: highAccuracyLocation,
      );
    }

    if (LocationService.coordinates == null) {
      if (kDebugMode) {
        print('Cannot calculate prayer times: location not available');
      }
      return;
    }

    try {
      final now = DateTime.now();
      final params = CalculationMethod.muslim_world_league.getParameters();
      params.madhab = _madhabForAsr(_asrCalculation);

      final prayerTimes = PrayerTimes(
        LocationService.coordinates!,
        DateComponents.from(now),
        params,
      );

      _currentPrayerTimes = PrayerTimesData(
        prayerTimes: prayerTimes,
        date: now,
        coordinates: LocationService.coordinates!,
        prayerAdjustments: _adjustmentsByPrayer(),
      );

      await _schedulePrayerNotifications();

      if (kDebugMode) {
        print('Prayer times calculated for ${now.toString()}');
        final nextPrayer = _currentPrayerTimes!.getNextPrayer();
        if (nextPrayer != null) {
          print('Next prayer: ${nextPrayer.name} at ${nextPrayer.time}');
        }
      }
    } catch (error) {
      if (kDebugMode) {
        print('Error calculating prayer times: $error');
      }
    }
  }

  static void _startPrayerMonitoring() {
    _prayerCheckTimer?.cancel();
    _prayerCheckTimer = Timer.periodic(const Duration(seconds: 20), (timer) {
      _checkPrayerTimes();
    });
  }

  static Future<void> _checkPrayerTimes() async {
    if (_currentPrayerTimes == null) {
      await calculatePrayerTimes();
      return;
    }

    final now = DateTime.now();
    if (!_isSameDate(_currentPrayerTimes!.date, now)) {
      await calculatePrayerTimes();
      return;
    }

    final allPrayers = _currentPrayerTimes!.getAllPrayerTimes();

    for (final prayerInfo in allPrayers) {
      if (!_adhanAlertsEnabled ||
          !(_enabledPrayerAlerts[prayerInfo.name] ?? true)) {
        continue;
      }

      final prayerStamp =
          '${prayerInfo.name}-${prayerInfo.time.year}-${prayerInfo.time.month}-${prayerInfo.time.day}';
      final secondsDiff = prayerInfo.time.difference(now).inSeconds;

      if (secondsDiff >= 0 &&
          secondsDiff <= 45 &&
          _lastNotifiedPrayer != prayerStamp) {
        await _triggerPrayerAlert(prayerInfo);
        _lastNotifiedPrayer = prayerStamp;
      }
    }
  }

  static Future<void> _triggerPrayerAlert(PrayerTimeInfo prayerInfo) async {
    if (kDebugMode) {
      print('Triggering prayer alert for ${prayerInfo.name}');
    }

    await NotificationService.showPrayerNotification(
      prayerInfo.name,
      style: _notificationStyleForMode(_adhanMode),
    );

    if (_adhanMode == AdhanAlertMode.fullAdhan) {
      await _playAdhan();
    }
  }

  static Future<void> _playAdhan() async {
    try {
      if (_audioPlayer == null) return;
      await _audioPlayer!.setAsset('assets/audio/adhan.mp3');
      await _audioPlayer!.play();
    } catch (error) {
      if (kDebugMode) {
        print('Error playing adhan: $error');
      }
    }
  }

  static Future<void> stopAdhan() async {
    try {
      await _audioPlayer?.stop();
    } catch (error) {
      if (kDebugMode) {
        print('Error stopping adhan: $error');
      }
    }
  }

  static Future<void> playAdhanPreview() async {
    if (!_adhanAlertsEnabled || _adhanMode != AdhanAlertMode.fullAdhan) {
      return;
    }
    await _playAdhan();
  }

  static Future<void> refreshPrayerData({
    bool forceLocation = true,
    bool requestPermission = true,
    bool highAccuracyLocation = true,
  }) async {
    if (forceLocation || LocationService.shouldRefreshCurrentLocation()) {
      await LocationService.getCurrentLocation(
        requestPermission: requestPermission,
        highAccuracy: highAccuracyLocation,
      );
    }
    await NotificationService.refreshLocalTimezone();
    await calculatePrayerTimes(
      requestPermission: requestPermission,
      highAccuracyLocation: highAccuracyLocation,
    );
    try {
      await NotificationService.scheduleFridayReminders();
    } catch (error) {
      if (kDebugMode) {
        print('Could not schedule Friday reminders: $error');
      }
    }
  }

  static Future<void> refreshForBackgroundTask() async {
    await _loadSettings();
    await LocationService.loadSavedLocation();
    await NotificationService.refreshLocalTimezone();
    await calculatePrayerTimes(
      requestPermission: false,
      highAccuracyLocation: false,
      allowLocationLookup: false,
    );
    try {
      await NotificationService.scheduleFridayReminders();
    } catch (error) {
      if (kDebugMode) {
        print('Could not schedule Friday reminders: $error');
      }
    }
  }

  static Future<void> refreshForLocationChange() async {
    await NotificationService.refreshLocalTimezone();
    await calculatePrayerTimes();
    try {
      await NotificationService.scheduleFridayReminders();
    } catch (error) {
      if (kDebugMode) {
        print('Could not schedule Friday reminders: $error');
      }
    }
  }

  static Future<void> setAdhanAlertsEnabled(bool enabled) async {
    _adhanAlertsEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_adhanAlertsEnabledKey, enabled);
    await _schedulePrayerNotifications();
  }

  static Future<void> setAdhanMode(AdhanAlertMode mode) async {
    _adhanMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_adhanModeKey, mode.name);
    await _schedulePrayerNotifications();
  }

  static Future<void> setAsrCalculation(AsrCalculation calculation) async {
    _asrCalculation = calculation;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_asrCalculationKey, calculation.name);
    await calculatePrayerTimes();
  }

  static Future<void> setPrayerAlertEnabled(
      String prayerName, bool enabled) async {
    _enabledPrayerAlerts[prayerName] = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_prayerToggleKeyPrefix$prayerName', enabled);
    await _schedulePrayerNotifications();
  }

  static Future<void> setPrayerAdjustmentMinutes(
    String prayerName,
    int minutes,
  ) async {
    if (!_prayerAdjustments.containsKey(prayerName)) return;

    final bounded = minutes
        .clamp(-maxPrayerAdjustmentMinutes, maxPrayerAdjustmentMinutes)
        .toInt();
    _prayerAdjustments[prayerName] = bounded;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_prayerAdjustmentKeyPrefix$prayerName', bounded);
    await calculatePrayerTimes();
  }

  static Future<void> resetPrayerAdjustments() async {
    final prefs = await SharedPreferences.getInstance();
    for (final prayerName in prayerNames) {
      _prayerAdjustments[prayerName] = 0;
      await prefs.remove('$_prayerAdjustmentKeyPrefix$prayerName');
    }
    await calculatePrayerTimes();
  }

  static Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    _adhanAlertsEnabled = prefs.getBool(_adhanAlertsEnabledKey) ?? true;

    final modeName = prefs.getString(_adhanModeKey);
    if (modeName != null) {
      _adhanMode = AdhanAlertMode.values.firstWhere(
        (mode) => mode.name == modeName,
        orElse: () => AdhanAlertMode.fullAdhan,
      );
    }

    final asrCalculationName = prefs.getString(_asrCalculationKey);
    if (asrCalculationName != null) {
      _asrCalculation = AsrCalculation.values.firstWhere(
        (calculation) => calculation.name == asrCalculationName,
        orElse: () => AsrCalculation.standard,
      );
    }

    for (final prayerName in _enabledPrayerAlerts.keys.toList()) {
      _enabledPrayerAlerts[prayerName] =
          prefs.getBool('$_prayerToggleKeyPrefix$prayerName') ?? true;
      _prayerAdjustments[prayerName] =
          prefs.getInt('$_prayerAdjustmentKeyPrefix$prayerName') ?? 0;
    }
  }

  static Future<void> _schedulePrayerNotifications() async {
    final prayerTimes = _currentPrayerTimes?.getAllPrayerTimes();
    if (prayerTimes == null) return;

    try {
      if (_adhanAlertsEnabled) {
        await NotificationService.schedulePrayerNotifications(
          prayerTimes: prayerTimes,
          enabledPrayers: _enabledPrayerAlerts,
          style: _notificationStyleForMode(_adhanMode),
        );
      } else {
        await NotificationService.cancelPrayerNotifications();
      }
    } catch (error) {
      if (kDebugMode) {
        print('Could not schedule prayer notifications: $error');
      }
    }

    try {
      await NotificationService.schedulePostPrayerQuranReminders(
        prayerTimes: prayerTimes,
      );
    } catch (error) {
      if (kDebugMode) {
        print('Could not schedule post-prayer Quran reminders: $error');
      }
    }
  }

  static Madhab _madhabForAsr(AsrCalculation calculation) {
    switch (calculation) {
      case AsrCalculation.standard:
        return Madhab.shafi;
      case AsrCalculation.hanafi:
        return Madhab.hanafi;
    }
  }

  static PrayerNotificationStyle _notificationStyleForMode(
      AdhanAlertMode mode) {
    switch (mode) {
      case AdhanAlertMode.fullAdhan:
        return PrayerNotificationStyle.adhan;
      case AdhanAlertMode.notificationOnly:
        return PrayerNotificationStyle.defaultTone;
      case AdhanAlertMode.silent:
        return PrayerNotificationStyle.silent;
    }
  }

  static Map<Prayer, Duration> _adjustmentsByPrayer() {
    return <Prayer, Duration>{
      Prayer.fajr: Duration(minutes: _prayerAdjustments['Fajr'] ?? 0),
      Prayer.dhuhr: Duration(minutes: _prayerAdjustments['Dhuhr'] ?? 0),
      Prayer.asr: Duration(minutes: _prayerAdjustments['Asr'] ?? 0),
      Prayer.maghrib: Duration(minutes: _prayerAdjustments['Maghrib'] ?? 0),
      Prayer.isha: Duration(minutes: _prayerAdjustments['Isha'] ?? 0),
    };
  }

  static bool _isSameDate(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }

  static void dispose() {
    _prayerCheckTimer?.cancel();
    _audioPlayer?.dispose();
  }

  @visibleForTesting
  static void resetForTesting() {
    _currentPrayerTimes = null;
    _prayerCheckTimer?.cancel();
    _prayerCheckTimer = null;
    _lastNotifiedPrayer = null;
    _adhanAlertsEnabled = true;
    _adhanMode = AdhanAlertMode.fullAdhan;
    _asrCalculation = AsrCalculation.standard;
    for (final prayerName in _enabledPrayerAlerts.keys.toList()) {
      _enabledPrayerAlerts[prayerName] = true;
      _prayerAdjustments[prayerName] = 0;
    }
  }
}
