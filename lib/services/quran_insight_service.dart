import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/quran.dart';
import '../models/quran_insight.dart';

class QuranInsightService {
  static const String _englishTranslationAsset =
      'assets/quran_translation_en_sahih.json';
  static const String _arabicTafsirAsset =
      'assets/quran_tafsir_ar_muyassar.json';
  static const Duration _networkTimeout = Duration(seconds: 12);

  static final NetworkAssetBundle _apiBundle = NetworkAssetBundle(
    Uri.parse('https://quranapi.pages.dev/api/'),
  );

  static final Map<String, String> _englishTranslationByVerseKey =
      <String, String>{};
  static final Map<String, String> _arabicTafsirByVerseKey = <String, String>{};
  static final Map<String, QuranTafsirEntry?> _ibnKathirCache =
      <String, QuranTafsirEntry?>{};
  static Future<void>? _englishTranslationLoad;
  static Future<void>? _arabicTafsirLoad;

  static Future<void> initialize() {
    return _ensureEnglishTranslationsLoaded();
  }

  static Future<List<QuranAyahTranslation>> getEnglishTranslationsForAyahs(
    List<Ayah> ayahs,
  ) async {
    if (_englishTranslationByVerseKey.isEmpty) {
      await _ensureEnglishTranslationsLoaded();
    }

    return ayahs
        .map((ayah) {
          final text = getCachedEnglishTranslation(ayah);
          if (text == null || text.trim().isEmpty) return null;
          return QuranAyahTranslation.fromAyah(
            ayah: ayah,
            text: text,
          );
        })
        .whereType<QuranAyahTranslation>()
        .toList(growable: false);
  }

  static Future<String?> getEnglishTranslationForAyah(Ayah ayah) async {
    if (_englishTranslationByVerseKey.isEmpty) {
      await _ensureEnglishTranslationsLoaded();
    }
    return getCachedEnglishTranslation(ayah);
  }

  static String? getCachedEnglishTranslation(Ayah ayah) {
    return _englishTranslationByVerseKey[_verseKeyForAyah(ayah)];
  }

  static Future<QuranTafsirEntry?> getArabicMuyassarTafsir(Ayah ayah) async {
    if (_arabicTafsirByVerseKey.isEmpty) {
      await _ensureArabicTafsirLoaded();
    }
    final content = _arabicTafsirByVerseKey[_verseKeyForAyah(ayah)]?.trim();
    if (content == null || content.isEmpty) return null;

    return QuranTafsirEntry(
      author: 'Tafsir Muyassar',
      groupVerse: null,
      content: content,
      sourceLabel: 'King Fahad Quran Complex',
      isRtl: true,
    );
  }

  static Future<QuranTafsirEntry?> getIbnKathirTafsir(Ayah ayah) async {
    final cacheKey = '${ayah.surahNumber}:${ayah.numberInSurah}';
    if (_ibnKathirCache.containsKey(cacheKey)) {
      return _ibnKathirCache[cacheKey];
    }

    final jsonString = await _apiBundle
        .loadString('tafsir/${ayah.surahNumber}_${ayah.numberInSurah}.json')
        .timeout(_networkTimeout);
    final jsonData = json.decode(jsonString) as Map<String, dynamic>;
    final tafsir = parseIbnKathirTafsir(jsonData);
    _ibnKathirCache[cacheKey] = tafsir;
    return tafsir;
  }

  static Future<void> _ensureEnglishTranslationsLoaded() {
    _englishTranslationLoad ??= _loadEnglishTranslations().catchError((error) {
      _englishTranslationLoad = null;
      throw error;
    });
    return _englishTranslationLoad!;
  }

  static Future<void> _ensureArabicTafsirLoaded() {
    _arabicTafsirLoad ??= _loadArabicTafsir().catchError((error) {
      _arabicTafsirLoad = null;
      throw error;
    });
    return _arabicTafsirLoad!;
  }

  static Future<void> _loadEnglishTranslations() async {
    final translationString = await _loadUtf8Asset(_englishTranslationAsset);
    _englishTranslationByVerseKey
      ..clear()
      ..addAll(
        parseVerseKeyTextMap(
          json.decode(translationString) as Map<String, dynamic>,
        ),
      );
  }

  static Future<void> _loadArabicTafsir() async {
    final tafsirString = await _loadUtf8Asset(_arabicTafsirAsset);
    _arabicTafsirByVerseKey
      ..clear()
      ..addAll(
        parseVerseKeyTextMap(
          json.decode(tafsirString) as Map<String, dynamic>,
        ),
      );
  }

  static Future<String> _loadUtf8Asset(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    return utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  static String _verseKeyForAyah(Ayah ayah) {
    return '${ayah.surahNumber}:${ayah.numberInSurah}';
  }

  @visibleForTesting
  static Map<int, String> parseEnglishTranslationMap(
    Map<String, dynamic> jsonData,
  ) {
    final rawTranslations = jsonData['english'];
    if (rawTranslations is! List) return const <int, String>{};

    return <int, String>{
      for (var index = 0; index < rawTranslations.length; index += 1)
        index + 1: rawTranslations[index].toString(),
    };
  }

  @visibleForTesting
  static Map<String, String> parseVerseKeyTextMap(
    Map<String, dynamic> jsonData,
  ) {
    final rawAyahs = jsonData['ayahs'];
    if (rawAyahs is! Map) return const <String, String>{};

    return <String, String>{
      for (final entry in rawAyahs.entries)
        if (entry.value != null && entry.value.toString().trim().isNotEmpty)
          entry.key.toString(): entry.value.toString().trim(),
    };
  }

  @visibleForTesting
  static QuranTafsirEntry? parseIbnKathirTafsir(
    Map<String, dynamic> jsonData,
  ) {
    final rawTafsirs = jsonData['tafsirs'];
    if (rawTafsirs is! List) return null;

    for (final rawEntry in rawTafsirs) {
      if (rawEntry is! Map<String, dynamic>) continue;
      final author = rawEntry['author']?.toString();
      if (author != 'Ibn Kathir') continue;

      final content = rawEntry['content']?.toString().trim();
      if (content == null || content.isEmpty) return null;

      return QuranTafsirEntry(
        author: 'Ibn Kathir',
        groupVerse: rawEntry['groupVerse']?.toString(),
        content: cleanTafsirText(content),
        sourceLabel: 'Quran.com',
      );
    }

    return null;
  }

  @visibleForTesting
  static String cleanTafsirText(String input) {
    return input
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
        .replaceAllMapped(
          RegExp(r'\*\*([^*]+)\*\*'),
          (match) => match.group(1) ?? '',
        )
        .replaceAllMapped(
          RegExp(r'__([^_]+)__'),
          (match) => match.group(1) ?? '',
        )
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .trim();
  }

  @visibleForTesting
  static void clearCaches() {
    _englishTranslationByVerseKey.clear();
    _arabicTafsirByVerseKey.clear();
    _ibnKathirCache.clear();
    _englishTranslationLoad = null;
    _arabicTafsirLoad = null;
  }
}
