import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/quran.dart';
import 'quran_insight_service.dart';
import 'worship_progress_service.dart';

class QuranFontOption {
  final String id;
  final String label;
  final String? fontFamily;

  const QuranFontOption({
    required this.id,
    required this.label,
    required this.fontFamily,
  });
}

class QuranReciterOption {
  final String id;
  final String name;
  final String baseUrl;

  const QuranReciterOption({
    required this.id,
    required this.name,
    required this.baseUrl,
  });
}

class QuranSearchResult {
  const QuranSearchResult({
    required this.ayah,
    required this.surah,
    required this.matchLabel,
  });

  final Ayah ayah;
  final Surah surah;
  final String matchLabel;

  String get verseKey => QuranService.verseKeyForAyah(ayah);
  int get page => ayah.page;
}

class SavedAyahEntry {
  const SavedAyahEntry({
    required this.ayah,
    required this.surah,
    required this.note,
  });

  final Ayah ayah;
  final Surah surah;
  final String note;

  String get verseKey => QuranService.verseKeyForAyah(ayah);
}

class QuranService {
  static QuranData? _quranData;
  static int _currentPage = 1;
  static const String _pageKey = 'quran_current_page';
  static const String _fontKey = 'quran_font_option';
  static const String _reciterKey = 'quran_reciter_option';
  static const String _bookmarksKey = 'quran_bookmarked_pages';
  static const String _savedAyahsKey = 'quran_saved_ayahs';
  static const String _ayahNotesKey = 'quran_ayah_notes';
  static const String _tajweedEnabledKey = 'quran_tajweed_enabled';

  static final AudioPlayer _audioPlayer = AudioPlayer();
  static bool _audioStateListenerAttached = false;
  static bool _isAudioPlaying = false;
  static int? _playingSurah;
  static String _selectedFontId = 'amiri';
  static String _selectedReciterId = 'alafasy';
  static bool _tajweedEnabled = true;
  static final Set<int> _bookmarkedPages = <int>{};
  static final Set<String> _savedAyahKeys = <String>{};
  static final Map<String, String> _ayahNotes = <String, String>{};
  static final ValueNotifier<bool> _readerChromeVisible =
      ValueNotifier<bool>(true);

  static const List<QuranFontOption> fontOptions = [
    QuranFontOption(
      id: 'amiri',
      label: 'Amiri',
      fontFamily: 'Amiri',
    ),
    QuranFontOption(
      id: 'dejavu',
      label: 'DejaVu Arabic',
      fontFamily: 'DejaVuArabic',
    ),
    QuranFontOption(
      id: 'system',
      label: 'System Arabic',
      fontFamily: null,
    ),
  ];

  static const List<QuranReciterOption> reciterOptions = [
    QuranReciterOption(
      id: 'alafasy',
      name: 'Mishary Alafasy',
      baseUrl: 'https://server8.mp3quran.net/afs',
    ),
    QuranReciterOption(
      id: 'sudais',
      name: 'Abdurrahman As-Sudais',
      baseUrl: 'https://server11.mp3quran.net/sds',
    ),
    QuranReciterOption(
      id: 'maher',
      name: 'Maher Al-Muaiqly',
      baseUrl: 'https://server12.mp3quran.net/maher',
    ),
    QuranReciterOption(
      id: 'shuraim',
      name: 'Saud Ash-Shuraim',
      baseUrl: 'https://server7.mp3quran.net/shur',
    ),
    QuranReciterOption(
      id: 'minshawi',
      name: 'Muhammad Siddiq Al-Minshawi',
      baseUrl: 'https://server10.mp3quran.net/minsh',
    ),
    QuranReciterOption(
      id: 'husary',
      name: 'Mahmoud Khalil Al-Husary',
      baseUrl: 'https://server13.mp3quran.net/husr',
    ),
  ];

  static QuranData? get quranData => _quranData;
  static int get currentPage => _currentPage;
  static bool get isAudioPlaying => _isAudioPlaying;
  static int? get playingSurah => _playingSurah;
  static Stream<PlayerState> get playerStateStream =>
      _audioPlayer.playerStateStream;
  static Stream<Duration> get positionStream => _audioPlayer.positionStream;
  static Stream<Duration?> get durationStream => _audioPlayer.durationStream;
  static Set<int> get bookmarkedPages => Set<int>.from(_bookmarkedPages);
  static Set<String> get savedAyahKeys => Set<String>.from(_savedAyahKeys);
  static int get savedAyahCount => _savedAyahKeys.length;
  static List<Surah> get allSurahs => _quranData?.surahs ?? const <Surah>[];
  static Duration get currentAudioPosition => _audioPlayer.position;
  static Duration? get currentAudioDuration => _audioPlayer.duration;
  static bool get isReaderChromeVisible => _readerChromeVisible.value;
  static bool get isTajweedEnabled => _tajweedEnabled;
  static ValueListenable<bool> get readerChromeVisibleListenable =>
      _readerChromeVisible;

  static QuranFontOption get selectedFontOption {
    return fontOptions.firstWhere(
      (item) => item.id == _selectedFontId,
      orElse: () => fontOptions.first,
    );
  }

  static QuranReciterOption get selectedReciterOption {
    return reciterOptions.firstWhere(
      (item) => item.id == _selectedReciterId,
      orElse: () => reciterOptions.first,
    );
  }

  static Future<void> initialize() async {
    await loadQuranData();
    await loadReadingProgress();
    await loadPreferences();
    await loadBookmarks();
    await loadSavedAyahs();
    await QuranInsightService.initialize();
    _bindAudioState();
  }

  static Future<void> loadQuranData() async {
    try {
      final String jsonString =
          await rootBundle.loadString('assets/quran.json');
      final Map<String, dynamic> jsonData = json.decode(jsonString);
      _quranData = QuranData.fromJson(jsonData);
    } catch (e) {
      if (kDebugMode) print('Error loading Quran data: $e');
    }
  }

  static Future<void> loadReadingProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentPage = prefs.getInt(_pageKey) ?? 1;
    } catch (e) {
      if (kDebugMode) print('Error loading reading progress: $e');
      _currentPage = 1;
    }
  }

  static Future<void> saveReadingProgress(int pageNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final normalized = pageNumber.clamp(1, getTotalPages());
      await prefs.setInt(_pageKey, normalized);
      _currentPage = normalized;
    } catch (e) {
      if (kDebugMode) print('Error saving reading progress: $e');
    }
  }

  static Future<void> loadBookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawBookmarks = prefs.getStringList(_bookmarksKey) ?? <String>[];
      _bookmarkedPages
        ..clear()
        ..addAll(rawBookmarks.map(int.tryParse).whereType<int>());
    } catch (error) {
      if (kDebugMode) {
        print('Error loading Quran bookmarks: $error');
      }
    }
  }

  static Future<void> toggleBookmark(int pageNumber) async {
    final normalized = pageNumber.clamp(1, getTotalPages());
    if (_bookmarkedPages.contains(normalized)) {
      _bookmarkedPages.remove(normalized);
    } else {
      _bookmarkedPages.add(normalized);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _bookmarksKey,
      (_bookmarkedPages.toList()..sort()).map((page) => '$page').toList(),
    );
  }

  static bool isBookmarked(int pageNumber) {
    return _bookmarkedPages.contains(pageNumber);
  }

  static Future<void> loadSavedAyahs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _savedAyahKeys
        ..clear()
        ..addAll(prefs.getStringList(_savedAyahsKey) ?? const <String>[]);

      final rawNotes = prefs.getString(_ayahNotesKey);
      _ayahNotes.clear();
      if (rawNotes != null && rawNotes.trim().isNotEmpty) {
        final decoded = json.decode(rawNotes);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final key = entry.key.toString();
            final value = entry.value?.toString().trim() ?? '';
            if (value.isNotEmpty) {
              _ayahNotes[key] = value;
              _savedAyahKeys.add(key);
            }
          }
        }
      }
    } catch (error) {
      if (kDebugMode) {
        print('Error loading saved Quran ayahs: $error');
      }
    }
  }

  static String verseKeyForAyah(Ayah ayah) {
    return '${ayah.surahNumber}:${ayah.numberInSurah}';
  }

  static bool isAyahSaved(Ayah ayah) {
    return _savedAyahKeys.contains(verseKeyForAyah(ayah));
  }

  static String getAyahNote(Ayah ayah) {
    return _ayahNotes[verseKeyForAyah(ayah)] ?? '';
  }

  static Future<void> toggleSavedAyah(Ayah ayah) async {
    final key = verseKeyForAyah(ayah);
    if (_savedAyahKeys.contains(key)) {
      _savedAyahKeys.remove(key);
      _ayahNotes.remove(key);
    } else {
      _savedAyahKeys.add(key);
    }
    await _persistSavedAyahs();
  }

  static Future<void> setAyahNote(Ayah ayah, String note) async {
    final key = verseKeyForAyah(ayah);
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      _ayahNotes.remove(key);
      if (!_savedAyahKeys.contains(key)) {
        await _persistSavedAyahs();
        return;
      }
    } else {
      _ayahNotes[key] = trimmed;
      _savedAyahKeys.add(key);
    }
    await _persistSavedAyahs();
  }

  static List<SavedAyahEntry> getSavedAyahs() {
    final entries = <SavedAyahEntry>[];
    for (final key in _savedAyahKeys) {
      final ayah = getAyahByVerseKey(key);
      if (ayah == null) continue;
      final surah = getSurahByNumber(ayah.surahNumber);
      if (surah == null) continue;
      entries.add(
        SavedAyahEntry(
          ayah: ayah,
          surah: surah,
          note: _ayahNotes[key] ?? '',
        ),
      );
    }
    entries.sort((left, right) {
      final surahCompare = left.ayah.surahNumber.compareTo(
        right.ayah.surahNumber,
      );
      if (surahCompare != 0) return surahCompare;
      return left.ayah.numberInSurah.compareTo(right.ayah.numberInSurah);
    });
    return entries;
  }

  static Ayah? getAyahByVerseKey(String verseKey) {
    final parts = verseKey.split(':');
    if (parts.length != 2) return null;
    final surahNumber = int.tryParse(parts[0]);
    final ayahNumber = int.tryParse(parts[1]);
    if (surahNumber == null || ayahNumber == null) return null;

    final surah = getSurahByNumber(surahNumber);
    if (surah == null) return null;
    try {
      return surah.ayahs.firstWhere(
        (ayah) => ayah.numberInSurah == ayahNumber,
      );
    } catch (_) {
      return null;
    }
  }

  static List<QuranSearchResult> searchAyahs(
    String query, {
    int limit = 40,
  }) {
    final trimmed = query.trim();
    if (trimmed.isEmpty || _quranData == null) {
      return const <QuranSearchResult>[];
    }

    final verseMatch =
        RegExp(r'^(\d{1,3})\s*[:.\- ]\s*(\d{1,3})$').firstMatch(trimmed);
    if (verseMatch != null) {
      final ayah = getAyahByVerseKey(
        '${verseMatch.group(1)}:${verseMatch.group(2)}',
      );
      final surah = ayah == null ? null : getSurahByNumber(ayah.surahNumber);
      if (ayah != null && surah != null) {
        return <QuranSearchResult>[
          QuranSearchResult(
            ayah: ayah,
            surah: surah,
            matchLabel: 'Verse reference',
          ),
        ];
      }
    }

    final normalizedQuery = _normalizeSearchText(trimmed);
    final results = <QuranSearchResult>[];
    for (final surah in _quranData!.surahs) {
      final surahText = _normalizeSearchText(
        '${surah.number} ${surah.englishName} '
        '${surah.englishNameTranslation} ${surah.revelationType}',
      );
      final surahMatches = surahText.contains(normalizedQuery);

      for (final ayah in surah.ayahs) {
        final verseKey = verseKeyForAyah(ayah);
        final verseText = _normalizeSearchText(ayah.text);
        final translationText = _normalizeSearchText(
          QuranInsightService.getCachedEnglishTranslation(ayah) ?? '',
        );
        final metaText = _normalizeSearchText(
          '$verseKey page ${ayah.page} juz ${ayah.juz}',
        );
        final matchesVerse = verseText.contains(normalizedQuery);
        final matchesTranslation = translationText.contains(normalizedQuery);
        final matchesMeta = metaText.contains(normalizedQuery);

        if (!surahMatches &&
            !matchesVerse &&
            !matchesTranslation &&
            !matchesMeta) {
          continue;
        }

        results.add(
          QuranSearchResult(
            ayah: ayah,
            surah: surah,
            matchLabel: matchesVerse
                ? 'Arabic text'
                : matchesTranslation
                    ? 'English meaning'
                    : surahMatches
                        ? surah.englishName
                        : verseKey,
          ),
        );
        if (results.length >= limit) return results;
      }
    }

    return results;
  }

  static List<Ayah> getAyahsForPage(
    int pageNumber, {
    int? focusSurahNumber,
  }) {
    if (_quranData == null) return [];

    final allAyahs = <Ayah>[];
    for (final surah in _quranData!.surahs) {
      for (final ayah in surah.ayahs) {
        if (ayah.page == pageNumber) {
          allAyahs.add(ayah);
        }
      }
    }

    if (focusSurahNumber != null) {
      final focusedAyahs = allAyahs
          .where((ayah) => ayah.surahNumber == focusSurahNumber)
          .toList(growable: false);
      if (focusedAyahs.isNotEmpty) return focusedAyahs;
    }

    return allAyahs;
  }

  static List<Ayah> getDisplayAyahsForPage(
    int pageNumber, {
    int? focusSurahNumber,
  }) {
    final pageAyahs = getAyahsForPage(
      pageNumber,
      focusSurahNumber: focusSurahNumber,
    );
    if (pageAyahs.isEmpty) return pageAyahs;

    final expandedAyahs = <Ayah>[];
    var startIndex = 0;

    while (startIndex < pageAyahs.length) {
      final surahNumber = pageAyahs[startIndex].surahNumber;
      var endIndex = startIndex + 1;
      while (endIndex < pageAyahs.length &&
          pageAyahs[endIndex].surahNumber == surahNumber) {
        endIndex += 1;
      }

      final sectionAyahs = pageAyahs.sublist(startIndex, endIndex);
      final firstAyah = sectionAyahs.first;
      final firstSurahPage = getFirstPageForSurah(surahNumber);

      if (firstAyah.numberInSurah > 1 && firstSurahPage == pageNumber - 1) {
        final openingAyahs = getAyahsForPage(
          firstSurahPage,
          focusSurahNumber: surahNumber,
        ).where(
          (ayah) => ayah.numberInSurah < firstAyah.numberInSurah,
        );
        expandedAyahs.addAll(openingAyahs);
      }

      expandedAyahs.addAll(sectionAyahs);
      startIndex = endIndex;
    }

    return expandedAyahs;
  }

  static Future<void> _persistSavedAyahs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _savedAyahsKey,
      (_savedAyahKeys.toList()..sort()),
    );
    await prefs.setString(_ayahNotesKey, json.encode(_ayahNotes));
  }

  static String _normalizeSearchText(String value) {
    return value
        .replaceFirst('\ufeff', '')
        .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
        .replaceAll('ٱ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('أ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .toLowerCase();
  }

  static String getSurahName(int surahNumber) {
    if (_quranData == null) return '';

    try {
      final surah =
          _quranData!.surahs.firstWhere((s) => s.number == surahNumber);
      return surah.englishName;
    } catch (e) {
      return '';
    }
  }

  static Surah? getSurahByNumber(int surahNumber) {
    if (_quranData == null) return null;
    try {
      return _quranData!.surahs.firstWhere((s) => s.number == surahNumber);
    } catch (_) {
      return null;
    }
  }

  static List<Surah> getSurahsForPage(
    int pageNumber, {
    int? focusSurahNumber,
  }) {
    if (_quranData == null) return const [];
    final surahNumbers = <int>[];
    for (final ayah in getAyahsForPage(
      pageNumber,
      focusSurahNumber: focusSurahNumber,
    )) {
      if (!surahNumbers.contains(ayah.surahNumber)) {
        surahNumbers.add(ayah.surahNumber);
      }
    }
    return surahNumbers
        .map(getSurahByNumber)
        .whereType<Surah>()
        .toList(growable: false);
  }

  static int? getJuzForPage(
    int pageNumber, {
    int? focusSurahNumber,
  }) {
    final ayahs = getAyahsForPage(
      pageNumber,
      focusSurahNumber: focusSurahNumber,
    );
    if (ayahs.isEmpty) return null;
    return ayahs.first.juz;
  }

  static String getSurahNamesForPage(
    int pageNumber, {
    int? focusSurahNumber,
  }) {
    final surahs = getSurahsForPage(
      pageNumber,
      focusSurahNumber: focusSurahNumber,
    );
    if (surahs.isEmpty) return 'No surah';
    if (surahs.length == 1) return surahs.first.englishName;
    return surahs.map((surah) => surah.englishName).join(' • ');
  }

  static int getFirstPageForSurah(int surahNumber) {
    final surah = getSurahByNumber(surahNumber);
    if (surah == null || surah.ayahs.isEmpty) return 1;
    return surah.ayahs.first.page;
  }

  static int getFirstPageForJuz(int juz) {
    if (_quranData == null) return 1;
    for (final surah in _quranData!.surahs) {
      for (final ayah in surah.ayahs) {
        if (ayah.juz == juz) {
          return ayah.page;
        }
      }
    }
    return 1;
  }

  static Ayah? getDailyAyah(DateTime date) {
    if (_quranData == null) return null;
    final allAyahs = <Ayah>[];
    for (final surah in _quranData!.surahs) {
      allAyahs.addAll(surah.ayahs);
    }
    if (allAyahs.isEmpty) return null;
    final dayOfYear = date.difference(DateTime(date.year, 1, 1)).inDays;
    return allAyahs[dayOfYear % allAyahs.length];
  }

  static String getSurahMeaning(int surahNumber) {
    final surah = getSurahByNumber(surahNumber);
    return surah?.englishNameTranslation ?? '';
  }

  static int getTotalPages() {
    return 604;
  }

  static int getNextUnreadPage() {
    return _currentPage.clamp(1, getTotalPages());
  }

  static int getPageAfter(int pageNumber) {
    final normalized = pageNumber.clamp(1, getTotalPages());
    return normalized >= getTotalPages() ? 1 : normalized + 1;
  }

  static Future<int> markPageRead(int pageNumber) async {
    final nextPage = getPageAfter(pageNumber);
    await WorshipProgressService.recordQuranPageRead(pageNumber);
    await saveReadingProgress(nextPage);
    return nextPage;
  }

  static int? getPrimarySurahForPage(
    int pageNumber, {
    int? focusSurahNumber,
  }) {
    final ayahs = getAyahsForPage(
      pageNumber,
      focusSurahNumber: focusSurahNumber,
    );
    if (ayahs.isEmpty) return null;
    return ayahs.first.surahNumber;
  }

  static Future<void> loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _selectedFontId = prefs.getString(_fontKey) ?? fontOptions.first.id;
      _selectedReciterId =
          prefs.getString(_reciterKey) ?? reciterOptions.first.id;
      _tajweedEnabled = prefs.getBool(_tajweedEnabledKey) ?? true;
    } catch (error) {
      if (kDebugMode) {
        print('Error loading Quran preferences: $error');
      }
    }
  }

  static Future<void> setSelectedFont(String fontId) async {
    if (!fontOptions.any((item) => item.id == fontId)) return;
    _selectedFontId = fontId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_fontKey, fontId);
  }

  static Future<void> setSelectedReciter(String reciterId) async {
    if (!reciterOptions.any((item) => item.id == reciterId)) return;
    _selectedReciterId = reciterId;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_reciterKey, reciterId);
  }

  static Future<void> setTajweedEnabled(bool enabled) async {
    _tajweedEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tajweedEnabledKey, enabled);
  }

  static Future<void> jumpToPage(int pageNumber) async {
    await saveReadingProgress(pageNumber);
  }

  static String buildSurahAudioUrl(int surahNumber) {
    final surahCode = surahNumber.toString().padLeft(3, '0');
    return '${selectedReciterOption.baseUrl}/$surahCode.mp3';
  }

  static Future<void> playSurahAudio(int surahNumber) async {
    try {
      final isSameSurah = _playingSurah == surahNumber;
      if (isSameSurah &&
          _audioPlayer.playing &&
          _audioPlayer.processingState != ProcessingState.completed) {
        await _audioPlayer.pause();
        _isAudioPlaying = false;
        return;
      }

      if (isSameSurah &&
          !_audioPlayer.playing &&
          _audioPlayer.processingState != ProcessingState.idle) {
        await _audioPlayer.play();
        _isAudioPlaying = true;
        return;
      }

      final audioUrl = buildSurahAudioUrl(surahNumber);
      await _audioPlayer.setUrl(audioUrl);
      await _audioPlayer.play();
      _playingSurah = surahNumber;
      _isAudioPlaying = true;
    } catch (error) {
      _isAudioPlaying = false;
      if (kDebugMode) {
        print('Error playing surah audio: $error');
      }
      rethrow;
    }
  }

  static Future<void> stopAudio() async {
    await _audioPlayer.stop();
    _isAudioPlaying = false;
    _playingSurah = null;
  }

  static Future<void> seekAudio(Duration position) async {
    await _audioPlayer.seek(position);
  }

  static void setReaderChromeVisible(bool visible) {
    if (_readerChromeVisible.value == visible) return;
    _readerChromeVisible.value = visible;
  }

  static void _bindAudioState() {
    if (_audioStateListenerAttached) return;
    _audioStateListenerAttached = true;
    _audioPlayer.playerStateStream.listen((state) {
      final completed = state.processingState == ProcessingState.completed;
      _isAudioPlaying = state.playing && !completed;
      if (completed) {
        _playingSurah = null;
      }
    });
  }
}
