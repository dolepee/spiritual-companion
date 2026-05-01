import 'package:flutter_test/flutter_test.dart';
import 'package:spiritual_companion/models/quran.dart';
import 'package:spiritual_companion/services/quran_insight_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(QuranInsightService.clearCaches);

  test('parses English surah translations by ayah number', () {
    final translations = QuranInsightService.parseEnglishTranslationMap({
      'english': [
        'In the Name of Allah-the Most Compassionate, Most Merciful.',
        'All praise is for Allah-Lord of all worlds',
      ],
    });

    expect(translations[1], startsWith('In the Name'));
    expect(translations[2], contains('Lord of all worlds'));
  });

  test('parses local verse keyed insight assets', () {
    final entries = QuranInsightService.parseVerseKeyTextMap({
      'ayahs': {
        '1:1': 'In the name of Allah',
        '1:2': 'All praise is due to Allah',
      },
    });

    expect(entries['1:1'], 'In the name of Allah');
    expect(entries['1:2'], contains('praise'));
  });

  test('extracts Ibn Kathir tafsir from tafsir response', () {
    final tafsir = QuranInsightService.parseIbnKathirTafsir({
      'tafsirs': [
        {
          'author': 'Maarif Ul Quran',
          'content': 'Another tafsir',
        },
        {
          'author': 'Ibn Kathir',
          'groupVerse': 'You are reading a tafsir for 18:1 to 18:4',
          'content': '## The Revelation\n\n**This** is a note.',
        },
      ],
    });

    expect(tafsir, isNotNull);
    expect(tafsir!.author, 'Ibn Kathir');
    expect(tafsir.groupVerse, contains('18:1'));
    expect(tafsir.content, 'The Revelation\n\nThis is a note.');
  });

  test('loads local Arabic tafsir for an ayah', () async {
    final tafsir = await QuranInsightService.getArabicMuyassarTafsir(
      Ayah(
        number: 1,
        text: '',
        numberInSurah: 1,
        juz: 1,
        manzil: 1,
        page: 1,
        ruku: 1,
        hizbQuarter: 1,
        sajda: '',
        surahNumber: 1,
      ),
    ).timeout(const Duration(seconds: 10));

    expect(tafsir, isNotNull);
    expect(tafsir!.author, 'Tafsir Muyassar');
    expect(tafsir.isRtl, isTrue);
    expect(tafsir.content, isNotEmpty);
  });
}
