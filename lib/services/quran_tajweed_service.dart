import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/quran_tajweed.dart';

class QuranTajweedService {
  static const Duration _networkTimeout = Duration(seconds: 12);

  static final NetworkAssetBundle _apiBundle = NetworkAssetBundle(
    Uri.parse('https://api.quran.com/api/v4/quran/verses/'),
  );

  static final Map<int, Map<String, List<QuranTajweedSegment>>> _pageCache =
      <int, Map<String, List<QuranTajweedSegment>>>{};
  static final Map<int, Future<Map<String, List<QuranTajweedSegment>>>>
      _pageFutures = <int, Future<Map<String, List<QuranTajweedSegment>>>>{};
  static bool _networkEnabled = true;

  static Future<Map<String, List<QuranTajweedSegment>>> getTajweedForPage(
    int pageNumber,
  ) {
    if (!_networkEnabled) {
      return Future.value(const <String, List<QuranTajweedSegment>>{});
    }

    final cached = _pageCache[pageNumber];
    if (cached != null) return Future.value(cached);

    return _pageFutures.putIfAbsent(pageNumber, () async {
      try {
        final jsonString = await _apiBundle
            .loadString('uthmani_tajweed?page_number=$pageNumber&per_page=50')
            .timeout(_networkTimeout);
        final jsonData = json.decode(jsonString) as Map<String, dynamic>;
        final parsed = parseTajweedPage(jsonData);
        _pageCache[pageNumber] = parsed;
        return parsed;
      } catch (_) {
        _pageFutures.remove(pageNumber);
        rethrow;
      }
    });
  }

  @visibleForTesting
  static Map<String, List<QuranTajweedSegment>> parseTajweedPage(
    Map<String, dynamic> jsonData,
  ) {
    final rawVerses = jsonData['verses'];
    if (rawVerses is! List) return const <String, List<QuranTajweedSegment>>{};

    return <String, List<QuranTajweedSegment>>{
      for (final rawVerse in rawVerses)
        if (rawVerse is Map<String, dynamic> &&
            rawVerse['verse_key'] != null &&
            rawVerse['text_uthmani_tajweed'] != null)
          rawVerse['verse_key'].toString(): parseTajweedSegments(
            rawVerse['text_uthmani_tajweed'].toString(),
          ),
    };
  }

  @visibleForTesting
  static List<QuranTajweedSegment> parseTajweedSegments(String markedText) {
    final segments = <QuranTajweedSegment>[];
    final tagPattern = RegExp(r'<[^>]+>');
    String? activeRuleClass;
    var isSkippingSpan = false;
    var cursor = 0;

    for (final match in tagPattern.allMatches(markedText)) {
      _addTextSegment(
        segments,
        markedText.substring(cursor, match.start),
        isSkippingSpan ? null : activeRuleClass,
        skip: isSkippingSpan,
      );

      final tag = match.group(0)!;
      final lowerTag = tag.toLowerCase();
      if (lowerTag.startsWith('</tajweed')) {
        activeRuleClass = null;
      } else if (lowerTag.startsWith('</span')) {
        isSkippingSpan = false;
      } else if (lowerTag.startsWith('<tajweed')) {
        activeRuleClass = _extractClassName(tag);
      } else if (lowerTag.startsWith('<span')) {
        isSkippingSpan = _extractClassName(tag) == 'end';
      }

      cursor = match.end;
    }

    _addTextSegment(
      segments,
      markedText.substring(cursor),
      isSkippingSpan ? null : activeRuleClass,
      skip: isSkippingSpan,
    );

    return segments;
  }

  static void _addTextSegment(
    List<QuranTajweedSegment> segments,
    String text,
    String? ruleClass, {
    required bool skip,
  }) {
    if (skip) return;

    final decoded = _decodeHtmlEntities(text);
    if (decoded.isEmpty) return;

    if (segments.isNotEmpty && segments.last.ruleClass == ruleClass) {
      final previous = segments.removeLast();
      segments.add(
        QuranTajweedSegment(
          text: '${previous.text}$decoded',
          ruleClass: ruleClass,
        ),
      );
      return;
    }

    segments.add(
      QuranTajweedSegment(
        text: decoded,
        ruleClass: ruleClass,
      ),
    );
  }

  static String? _extractClassName(String tag) {
    final match = RegExp(r'''class=["']?([^"'\s>]+)''').firstMatch(tag);
    return match?.group(1);
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }

  @visibleForTesting
  static void clearCaches() {
    _pageCache.clear();
    _pageFutures.clear();
  }

  @visibleForTesting
  static void debugSetNetworkEnabled(bool enabled) {
    _networkEnabled = enabled;
    if (!enabled) {
      clearCaches();
    }
  }
}
