import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiritual_companion/services/worship_progress_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await WorshipProgressService.resetForTesting();
  });

  test('tracks prayer completion for the current day only', () async {
    final dayOne = DateTime(2026, 5, 1);
    final dayTwo = DateTime(2026, 5, 2);

    await WorshipProgressService.initialize(now: dayOne);
    await WorshipProgressService.setPrayerCompleted('Fajr', true, date: dayOne);
    await WorshipProgressService.setPrayerCompleted(
      'Dhuhr',
      true,
      date: dayOne,
    );

    final dayOneSnapshot = await WorshipProgressService.snapshotForDate(dayOne);
    expect(dayOneSnapshot.completedPrayerCount, 2);
    expect(dayOneSnapshot.isPrayerComplete('fajr'), isTrue);

    final dayTwoSnapshot = await WorshipProgressService.snapshotForDate(dayTwo);
    expect(dayTwoSnapshot.completedPrayerCount, 0);
    expect(dayTwoSnapshot.isPrayerComplete('Fajr'), isFalse);
  });

  test('tracks Quran pages and advances streak once per reading day', () async {
    final dayOne = DateTime(2026, 5, 1);
    final dayTwo = DateTime(2026, 5, 2);
    final dayFour = DateTime(2026, 5, 4);

    await WorshipProgressService.initialize(now: dayOne);
    await WorshipProgressService.recordQuranPageRead(42, date: dayOne);
    await WorshipProgressService.recordQuranPageRead(42, date: dayOne);
    await WorshipProgressService.recordQuranPageRead(43, date: dayOne);

    final firstSnapshot = await WorshipProgressService.snapshotForDate(dayOne);
    expect(firstSnapshot.quranPagesRead, 2);
    expect(firstSnapshot.quranStreak, 1);

    await WorshipProgressService.recordQuranPageRead(44, date: dayTwo);
    final secondSnapshot = await WorshipProgressService.snapshotForDate(dayTwo);
    expect(secondSnapshot.quranPagesRead, 1);
    expect(secondSnapshot.quranStreak, 2);

    await WorshipProgressService.recordQuranPageRead(45, date: dayFour);
    final fourthSnapshot =
        await WorshipProgressService.snapshotForDate(dayFour);
    expect(fourthSnapshot.quranPagesRead, 1);
    expect(fourthSnapshot.quranStreak, 1);
  });

  test('clears visible Quran streak after a missed reading day', () async {
    final dayOne = DateTime(2026, 5, 1);
    final dayTwo = DateTime(2026, 5, 2);
    final dayThree = DateTime(2026, 5, 3);

    await WorshipProgressService.initialize(now: dayOne);
    await WorshipProgressService.recordQuranPageRead(42, date: dayOne);

    final secondSnapshot = await WorshipProgressService.snapshotForDate(dayTwo);
    expect(secondSnapshot.quranStreak, 1);

    final thirdSnapshot =
        await WorshipProgressService.snapshotForDate(dayThree);
    expect(thirdSnapshot.quranPagesRead, 0);
    expect(thirdSnapshot.quranStreak, 0);
  });
}
