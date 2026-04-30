import 'quran.dart';

class QuranAyahTranslation {
  final String verseKey;
  final int surahNumber;
  final int ayahNumber;
  final String text;

  const QuranAyahTranslation({
    required this.verseKey,
    required this.surahNumber,
    required this.ayahNumber,
    required this.text,
  });

  factory QuranAyahTranslation.fromAyah({
    required Ayah ayah,
    required String text,
  }) {
    return QuranAyahTranslation(
      verseKey: '${ayah.surahNumber}:${ayah.numberInSurah}',
      surahNumber: ayah.surahNumber,
      ayahNumber: ayah.numberInSurah,
      text: text,
    );
  }
}

class QuranTafsirEntry {
  final String author;
  final String? groupVerse;
  final String content;

  const QuranTafsirEntry({
    required this.author,
    required this.groupVerse,
    required this.content,
  });
}
