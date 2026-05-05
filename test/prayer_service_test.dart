import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiritual_companion/services/location_service.dart';
import 'package:spiritual_companion/services/prayer_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await LocationService.resetForTesting();
    PrayerService.resetForTesting();
  });

  tearDown(() async {
    await LocationService.resetForTesting();
    PrayerService.resetForTesting();
  });

  test('background refresh calculates from saved coordinates', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocationService.savedLatitudePreferenceKey: 6.5244,
      LocationService.savedLongitudePreferenceKey: 3.3792,
      LocationService.savedLocationUpdatedAtPreferenceKey:
          DateTime.utc(2026, 5, 5).toIso8601String(),
    });

    await PrayerService.refreshForBackgroundTask();

    final prayerTimes = PrayerService.currentPrayerTimes;
    expect(prayerTimes, isNotNull);
    expect(prayerTimes?.coordinates.latitude, closeTo(6.5244, 0.0001));
    expect(prayerTimes?.coordinates.longitude, closeTo(3.3792, 0.0001));
  });

  test('manual prayer adjustments are applied to calculated times', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      LocationService.savedLatitudePreferenceKey: 6.5244,
      LocationService.savedLongitudePreferenceKey: 3.3792,
      LocationService.savedLocationUpdatedAtPreferenceKey:
          DateTime.utc(2026, 5, 5).toIso8601String(),
      '${PrayerService.prayerAdjustmentPreferencePrefix}Asr': 7,
    });

    await PrayerService.refreshForBackgroundTask();

    final prayerTimes = PrayerService.currentPrayerTimes;
    expect(prayerTimes, isNotNull);

    final params = CalculationMethod.muslim_world_league.getParameters()
      ..madhab = Madhab.shafi;
    final rawPrayerTimes = PrayerTimes(
      prayerTimes!.coordinates,
      DateComponents.from(prayerTimes.date),
      params,
    );
    final adjustedAsr = prayerTimes
        .getAllPrayerTimes()
        .firstWhere((prayer) => prayer.name == 'Asr')
        .time;

    expect(adjustedAsr, rawPrayerTimes.asr.add(const Duration(minutes: 7)));
  });
}
