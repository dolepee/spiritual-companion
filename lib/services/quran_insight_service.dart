import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/quran.dart';
import '../models/quran_insight.dart';

class QuranInsightService {
  static const Duration _networkTimeout = Duration(seconds: 12);

  static final NetworkAssetBundle _apiBundle = NetworkAssetBundle(
    Uri.parse('https://quranapi.pages.dev/api/'),
  );

  static final Map<int, Map<int, String>> _englishTranslationCache =
      <int, Map<int, String>>{};
  static final Map<String, QuranTafsirEntry?> _ibnKathirCache =
      <String, QuranTafsirEntry?>{};

  static Future<List<QuranAyahTranslation>> getEnglishTranslationsForAyahs(
    List<Ayah> ayahs,
  ) async {
    final surahNumbers = ayahs.map((ayah) => ayah.surahNumber).toSet();

    await Future.wait(
      surahNumbers.map(_getEnglishTranslationsForSurah),
    );

    return ayahs
        .map((ayah) {
          final text =
              _englishTranslationCache[ayah.surahNumber]?[ayah.numberInSurah];
          if (text == null || text.trim().isEmpty) return null;
          return QuranAyahTranslation.fromAyah(
            ayah: ayah,
            text: text,
          );
        })
        .whereType<QuranAyahTranslation>()
        .toList(growable: false);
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

  static Future<Map<int, String>> _getEnglishTranslationsForSurah(
    int surahNumber,
  ) async {
    final cached = _englishTranslationCache[surahNumber];
    if (cached != null) return cached;

    final jsonString = await _apiBundle
        .loadString('$surahNumber.json')
        .timeout(_networkTimeout);
    final jsonData = json.decode(jsonString) as Map<String, dynamic>;
    final translations = parseEnglishTranslationMap(jsonData);
    _englishTranslationCache[surahNumber] = translations;
    return translations;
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
    _englishTranslationCache.clear();
    _ibnKathirCache.clear();
  }
}
