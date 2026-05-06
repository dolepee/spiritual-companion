import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiritual_companion/app_theme.dart';
import 'package:spiritual_companion/screens/quran_screen.dart';
import 'package:spiritual_companion/services/quran_insight_service.dart';
import 'package:spiritual_companion/services/quran_service.dart';
import 'package:spiritual_companion/services/quran_tajweed_service.dart';
import 'package:spiritual_companion/services/worship_progress_service.dart';
import 'package:spiritual_companion/widgets/quran_page_viewer.dart';
import 'package:spiritual_companion/widgets/quran_understanding_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    QuranTajweedService.debugSetNetworkEnabled(false);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuranService.initialize();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuranService.loadSavedAyahs();
    QuranService.setReaderChromeVisible(true);
    await QuranService.setTajweedEnabled(true);
    await WorshipProgressService.resetForTesting();
    await WorshipProgressService.initialize();
  });

  test('Surah Al-Kahf opening ayahs are present in the local Quran asset', () {
    final kahf = QuranService.getSurahByNumber(18);
    expect(kahf, isNotNull);
    expect(kahf!.ayahs.take(4).map((ayah) => ayah.numberInSurah), [1, 2, 3, 4]);

    final firstPage = QuranService.getFirstPageForSurah(18);
    final firstPageAyahs = QuranService.getAyahsForPage(firstPage);
    expect(
      firstPageAyahs
          .where((ayah) => ayah.surahNumber == 18)
          .take(4)
          .map((ayah) => ayah.numberInSurah),
      [1, 2, 3, 4],
    );
  });

  testWidgets('Al-Kahf continuation page includes the opening ayahs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: QuranPageViewer(pageNumber: 294),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Al-Kahf'), findsOneWidget);
    expect(find.textContaining('Ayahs 1-15'), findsOneWidget);
    expect(find.textContaining('Ayahs 5-15'), findsNothing);
    expect(find.text('1'), findsWidgets);
    expect(find.text('5'), findsWidgets);
  });

  testWidgets('Quran meaning sheet uses expanded continuation ayahs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const QuranScreen(initialPage: 294),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.textContaining('Ayahs 1-15'), findsWidgets);

    await tester.tap(find.text('Meaning'));
    await tester.pumpAndSettle();

    expect(find.text('Page 294'), findsWidgets);
    expect(find.text('Al-Kahf 1', skipOffstage: false), findsOneWidget);
  });

  testWidgets('Quran reader toggles chrome and opens the manage sheet', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const QuranScreen(),
      ),
    );

    final openingAyah = QuranService.getAyahByVerseKey('1:1');
    expect(openingAyah, isNotNull);
    expect(
      QuranInsightService.getCachedEnglishTranslation(openingAyah!),
      contains('In the name of Allah'),
    );

    await tester.pumpAndSettle();

    expect(find.byType(QuranPageViewer), findsWidgets);
    expect(QuranService.isReaderChromeVisible, isTrue);
    expect(find.byIcon(Icons.translate_rounded), findsWidgets);
    expect(find.text('Meaning'), findsOneWidget);
    expect(find.text('Tajweed on'), findsOneWidget);
    expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(QuranPageViewer).first));
    await tester.pumpAndSettle();

    expect(QuranService.isReaderChromeVisible, isFalse);

    await tester.tapAt(tester.getCenter(find.byType(QuranPageViewer).first));
    await tester.pumpAndSettle();

    expect(QuranService.isReaderChromeVisible, isTrue);
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Manage your reading'), findsOneWidget);
    expect(find.text('Last read'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Search Quran'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Lord of the worlds');
    await tester.pumpAndSettle();

    expect(find.text('English meaning'), findsOneWidget);
    expect(find.text('Tafsir'), findsOneWidget);

    await tester.tap(find.text('Reader'));
    await tester.pumpAndSettle();

    expect(find.text('Reader settings'), findsOneWidget);
    expect(find.text('Color-coded tajweed'), findsOneWidget);
  });

  testWidgets('focused Al-Kahf stays focused after page navigation', (
    WidgetTester tester,
  ) async {
    final kahf = QuranService.getSurahByNumber(18);
    expect(kahf, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: QuranScreen(initialSurah: kahf),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Al-Kahf'), findsWidgets);
    expect(find.text('Al-Israa'), findsNothing);

    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Al-Kahf'), findsWidgets);
    expect(find.text('Al-Israa'), findsNothing);
  });

  testWidgets('Quran understanding sheet highlights a selected ayah', (
    WidgetTester tester,
  ) async {
    final selectedAyah = QuranService.getAyahByVerseKey('1:2');
    expect(selectedAyah, isNotNull);
    expect(
      QuranInsightService.getCachedEnglishTranslation(selectedAyah!),
      contains('Lord of the worlds'),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: QuranUnderstandingSheet(
            pageNumber: selectedAyah.page,
            ayahs: QuranService.getAyahsForPage(selectedAyah.page),
            arabicFontFamily: QuranService.selectedFontOption.fontFamily,
            initialAyah: selectedAyah,
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.text('Al-Faatiha 2'), findsWidgets);
    expect(find.text('Selected ayah', skipOffstage: false), findsOneWidget);
    expect(find.textContaining('Selected ayah shown first'), findsOneWidget);
    expect(
      find.textContaining('Lord of the worlds', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('Quran reader can toggle tajweed colors and open the guide', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const QuranScreen(),
      ),
    );

    await tester.pumpAndSettle();

    expect(QuranService.isTajweedEnabled, isTrue);
    expect(find.text('Tajweed on'), findsOneWidget);

    await tester.tap(find.text('Tajweed on'));
    await tester.pumpAndSettle();

    expect(QuranService.isTajweedEnabled, isFalse);
    expect(find.text('Tajweed off'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.info_outline_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Tajweed colors'), findsOneWidget);
    expect(find.text('Madd'), findsOneWidget);
  });
}
