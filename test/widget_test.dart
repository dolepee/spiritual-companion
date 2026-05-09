import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiritual_companion/main.dart';
import 'package:spiritual_companion/services/notification_service.dart';
import 'package:spiritual_companion/services/quran_service.dart';
import 'package:spiritual_companion/services/quran_tajweed_service.dart';
import 'package:spiritual_companion/services/worship_progress_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    QuranTajweedService.debugSetNetworkEnabled(false);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuranService.initialize();
  });

  setUp(() async {
    QuranService.setReaderChromeVisible(true);
    await WorshipProgressService.resetForTesting();
    await WorshipProgressService.initialize();
  });

  testWidgets('main navigation is visible', (WidgetTester tester) async {
    await tester.pumpWidget(const SpiritualCompanionApp());
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Prayer'), findsOneWidget);
    expect(find.text('Quran'), findsOneWidget);
    expect(find.text('Dates'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Spiritual Companion'), findsOneWidget);
    expect(find.text('Assalamu Alaikum'), findsNothing);
    expect(find.text('Peace for your evening'), findsNothing);
    expect(find.text('Daily Worship'), findsOneWidget);
    expect(find.text('Quran pages'), findsOneWidget);
    expect(find.text('Prayer checklist'), findsNothing);
    expect(find.text('Salah today'), findsNothing);
  });

  testWidgets('Quran tab hides main navigation and exits back to the last tab',
      (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SpiritualCompanionApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Quran'));
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey<String>('main-nav-hidden')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('quran-reader-back')),
        findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('quran-reader-back')));
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey<String>('main-nav-visible')), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('settings shows reminder diagnostics and prayer adjustments', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SpiritualCompanionApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    expect(find.text('Manual time adjustments'), findsOneWidget);
    expect(find.text('Reminder Reliability'), findsOneWidget);
    expect(find.text('Next Quran reminder'), findsOneWidget);
    expect(find.text('Plugin not ready'), findsOneWidget);
  });

  testWidgets(
    'post-prayer Quran notification opens continuation page and saves next page',
    (WidgetTester tester) async {
      await QuranService.saveReadingProgress(42);

      await tester.pumpWidget(const SpiritualCompanionApp());
      await tester.pumpAndSettle();

      NotificationService.debugHandleNotificationPayload(
        'quran-after-prayer:Asr',
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey<String>('main-nav-hidden')),
          findsOneWidget);
      expect(find.textContaining('Quran after Asr'), findsOneWidget);
      expect(find.textContaining('page 42'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('post-prayer-complete-page')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('post-prayer-complete-page')),
      );
      await tester.pumpAndSettle();

      expect(QuranService.currentPage, 43);
      final worshipSnapshot =
          await WorshipProgressService.snapshotForDate(DateTime.now());
      expect(worshipSnapshot.quranPagesRead, 1);
      expect(find.textContaining('Continue from page 43'), findsOneWidget);
    },
  );

  testWidgets('manual Quran reading updates the home Quran page count', (
    WidgetTester tester,
  ) async {
    await QuranService.saveReadingProgress(42);

    await tester.pumpWidget(const SpiritualCompanionApp());
    await tester.pumpAndSettle();

    expect(find.text('0 / 5'), findsOneWidget);

    await tester.tap(find.text('Quran'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mark read'));
    await tester.pumpAndSettle();

    expect(QuranService.currentPage, 43);

    await tester.tap(find.byKey(const ValueKey<String>('quran-reader-back')));
    await tester.pumpAndSettle();

    expect(find.text('1 / 5'), findsOneWidget);
  });

  testWidgets('Friday Al-Kahf notification opens the surah from ayah 1', (
    WidgetTester tester,
  ) async {
    await QuranService.saveReadingProgress(294);

    await tester.pumpWidget(const SpiritualCompanionApp());
    await tester.pumpAndSettle();

    NotificationService.debugHandleNotificationPayload(
      NotificationService.fridayAlKahfPayload,
    );
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey<String>('main-nav-hidden')), findsOneWidget);
    expect(find.text('Al-Kahf'), findsWidgets);
    expect(find.textContaining('Ayahs 1-4'), findsWidgets);
    expect(find.textContaining('Ayahs 5-15'), findsNothing);
    expect(find.text('Mark read'), findsNothing);
  });
}
