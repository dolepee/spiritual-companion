import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spiritual_companion/services/quran_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuranService.initialize();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await QuranService.loadSavedAyahs();
  });

  test('search finds ayahs by verse reference and surah name', () {
    final verseResults = QuranService.searchAyahs('18:1');
    expect(verseResults, isNotEmpty);
    expect(verseResults.first.verseKey, '18:1');
    expect(verseResults.first.surah.englishName, 'Al-Kahf');

    final surahResults = QuranService.searchAyahs('Kahf');
    expect(surahResults, isNotEmpty);
    expect(
      surahResults.any((result) => result.surah.englishName == 'Al-Kahf'),
      isTrue,
    );

    final meaningResults = QuranService.searchAyahs('Lord of the worlds');
    expect(meaningResults, isNotEmpty);
    expect(meaningResults.first.verseKey, '1:2');
    expect(meaningResults.first.matchLabel, 'English meaning');
  });

  test('focused Al-Kahf page exposes the opening ayahs first', () {
    final firstPage = QuranService.getFirstPageForSurah(18);
    expect(firstPage, 293);

    final focusedFirstPage = QuranService.getAyahsForPage(
      firstPage,
      focusSurahNumber: 18,
    );
    expect(focusedFirstPage.map((ayah) => ayah.surahNumber).toSet(), {18});
    expect(
      focusedFirstPage.map((ayah) => ayah.numberInSurah),
      [1, 2, 3, 4],
    );

    final openingFive = <int>[
      ...focusedFirstPage.map((ayah) => ayah.numberInSurah),
      ...QuranService.getAyahsForPage(
        firstPage + 1,
        focusSurahNumber: 18,
      ).map((ayah) => ayah.numberInSurah),
    ].take(5).toList();
    expect(openingFive, [1, 2, 3, 4, 5]);
  });

  test('display ayahs include Al-Kahf opening ayahs on first continuation page',
      () {
    final displayAyahs = QuranService.getDisplayAyahsForPage(
      QuranService.getFirstPageForSurah(18) + 1,
      focusSurahNumber: 18,
    );
    final kahfAyahNumbers = displayAyahs
        .where((ayah) => ayah.surahNumber == 18)
        .map((ayah) => ayah.numberInSurah);

    expect(
        kahfAyahNumbers.take(15), List<int>.generate(15, (index) => index + 1));
  });

  test('focused Al-Kahf page keeps metadata on Al-Kahf', () {
    final firstPage = QuranService.getFirstPageForSurah(18);

    expect(QuranService.getPrimarySurahForPage(firstPage), 17);
    expect(QuranService.getSurahNamesForPage(firstPage), contains('Al-Israa'));

    expect(
      QuranService.getPrimarySurahForPage(firstPage, focusSurahNumber: 18),
      18,
    );
    expect(
      QuranService.getSurahNamesForPage(firstPage, focusSurahNumber: 18),
      'Al-Kahf',
    );
  });

  test('search normalizes Arabic diacritics and common letters', () {
    final results = QuranService.searchAyahs('الحمد');
    expect(results, isNotEmpty);
    expect(results.first.verseKey, '1:2');
  });

  test('saves ayahs and persists reflection notes', () async {
    final ayah = QuranService.getAyahByVerseKey('18:10');
    expect(ayah, isNotNull);

    await QuranService.setAyahNote(ayah!, 'Remember the cave dua.');

    expect(QuranService.isAyahSaved(ayah), isTrue);
    expect(QuranService.getAyahNote(ayah), 'Remember the cave dua.');

    final saved = QuranService.getSavedAyahs();
    expect(saved, hasLength(1));
    expect(saved.first.verseKey, '18:10');
    expect(saved.first.note, 'Remember the cave dua.');

    await QuranService.loadSavedAyahs();
    expect(QuranService.getAyahNote(ayah), 'Remember the cave dua.');

    await QuranService.toggleSavedAyah(ayah);
    expect(QuranService.isAyahSaved(ayah), isFalse);
    expect(QuranService.getAyahNote(ayah), isEmpty);
  });
}
