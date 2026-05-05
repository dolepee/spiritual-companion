import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiritual_companion/models/prayer_times.dart';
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

  test('next prayer uses earliest adjusted time across midnight', () {
    final reference = DateTime(2026, 5, 5, 0, 10);
    final data = _buildPrayerTimesData(
      prayerAdjustments: {
        Prayer.isha: _ishaAdjustmentForPreviousDayTarget(
          reference.add(const Duration(minutes: 10)),
        ),
      },
    );

    final nextPrayer = data.getNextPrayer(now: reference);

    expect(nextPrayer, isNotNull);
    expect(nextPrayer!.prayer, Prayer.isha);
    expect(nextPrayer.time, reference.add(const Duration(minutes: 10)));
    expect(nextPrayer.time.isBefore(data.prayerTimes.fajr), isTrue);
  });

  test('current prayer does not use future adjusted previous Isha', () {
    final reference = DateTime(2026, 5, 5, 0, 10);
    final data = _buildPrayerTimesData(
      prayerAdjustments: {
        Prayer.isha: _ishaAdjustmentForPreviousDayTarget(
          reference.add(const Duration(minutes: 10)),
        ),
      },
    );

    final currentPrayer = data.getCurrentPrayer(now: reference);
    final sameDayIsha = data
        .getAllPrayerTimes(now: reference)
        .firstWhere((prayer) => prayer.prayer == Prayer.isha);

    expect(currentPrayer, isNotNull);
    expect(currentPrayer!.prayer, Prayer.maghrib);
    expect(currentPrayer.time.isBefore(reference), isTrue);
    expect(sameDayIsha.isCurrent, isFalse);
  });
}

PrayerTimesData _buildPrayerTimesData({
  Map<Prayer, Duration> prayerAdjustments = const <Prayer, Duration>{},
}) {
  final coordinates = Coordinates(6.5244, 3.3792);
  final params = CalculationMethod.muslim_world_league.getParameters()
    ..madhab = Madhab.shafi;
  final date = DateTime(2026, 5, 5);
  return PrayerTimesData(
    prayerTimes: PrayerTimes(
      coordinates,
      DateComponents.from(date),
      params,
    ),
    date: date,
    coordinates: coordinates,
    prayerAdjustments: prayerAdjustments,
  );
}

Duration _ishaAdjustmentForPreviousDayTarget(DateTime target) {
  final coordinates = Coordinates(6.5244, 3.3792);
  final params = CalculationMethod.muslim_world_league.getParameters()
    ..madhab = Madhab.shafi;
  final previousDayTimes = PrayerTimes(
    coordinates,
    DateComponents.from(target.subtract(const Duration(days: 1))),
    params,
  );
  return target.difference(previousDayTimes.isha);
}
