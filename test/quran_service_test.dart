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
