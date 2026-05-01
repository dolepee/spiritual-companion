import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WorshipDaySnapshot {
  const WorshipDaySnapshot({
    required this.dateKey,
    required this.completedPrayers,
    required this.quranPagesRead,
    required this.quranStreak,
  });

  final String dateKey;
  final Set<String> completedPrayers;
  final int quranPagesRead;
  final int quranStreak;

  int get completedPrayerCount => completedPrayers.length;
  double get prayerProgress => completedPrayerCount / 5;
  double get quranPageGoalProgress => (quranPagesRead / 5).clamp(0.0, 1.0);

  bool isPrayerComplete(String prayerName) {
    return completedPrayers.contains(WorshipProgressService.normalizePrayerName(
      prayerName,
    ));
  }
}

class WorshipProgressService {
  static const List<String> prayerNames = <String>[
    'Fajr',
    'Dhuhr',
    'Asr',
    'Maghrib',
    'Isha',
  ];

  static const String _prayerDateKey = 'worship_prayer_date';
  static const String _completedPrayersKey = 'worship_completed_prayers';
  static const String _quranDateKey = 'worship_quran_date';
  static const String _quranPagesKey = 'worship_quran_pages';
  static const String _quranStreakKey = 'worship_quran_streak';
  static const String _quranLastReadDateKey = 'worship_quran_last_read_date';

  static final Set<String> _completedPrayers = <String>{};
  static final Set<int> _quranPagesReadToday = <int>{};
  static String _prayerDate = _dateKey(DateTime.now());
  static String _quranDate = _dateKey(DateTime.now());
  static int _quranStreak = 0;
  static String? _lastQuranReadDate;
  static bool _initialized = false;

  static WorshipDaySnapshot get todaySnapshot {
    final todayKey = _dateKey(DateTime.now());
    _syncInMemoryForDate(todayKey);
    return _snapshotFor(todayKey);
  }

  static Future<void> initialize({DateTime? now}) async {
    final dateKey = _dateKey(now ?? DateTime.now());
    final prefs = await SharedPreferences.getInstance();

    _prayerDate = prefs.getString(_prayerDateKey) ?? dateKey;
    _completedPrayers
      ..clear()
      ..addAll(
        (prefs.getStringList(_completedPrayersKey) ?? const <String>[])
            .map(normalizePrayerName)
            .where((name) => prayerNames.contains(name)),
      );

    _quranDate = prefs.getString(_quranDateKey) ?? dateKey;
    _quranPagesReadToday
      ..clear()
      ..addAll(
        (prefs.getStringList(_quranPagesKey) ?? const <String>[])
            .map(int.tryParse)
            .whereType<int>(),
      );
    _quranStreak = prefs.getInt(_quranStreakKey) ?? 0;
    _lastQuranReadDate = prefs.getString(_quranLastReadDateKey);
    _initialized = true;

    await _resetForDateIfNeeded(prefs, dateKey);
  }

  static Future<WorshipDaySnapshot> snapshotForDate(DateTime date) async {
    final dateKey = _dateKey(date);
    final prefs = await SharedPreferences.getInstance();
    await _ensureInitialized(date);
    await _resetForDateIfNeeded(prefs, dateKey);
    return _snapshotFor(dateKey);
  }

  static Future<void> setPrayerCompleted(
    String prayerName,
    bool completed, {
    DateTime? date,
  }) async {
    final dateKey = _dateKey(date ?? DateTime.now());
    final prefs = await SharedPreferences.getInstance();
    await _ensureInitialized(date ?? DateTime.now());
    await _resetForDateIfNeeded(prefs, dateKey);

    final normalized = normalizePrayerName(prayerName);
    if (!prayerNames.contains(normalized)) return;

    if (completed) {
      _completedPrayers.add(normalized);
    } else {
      _completedPrayers.remove(normalized);
    }

    await prefs.setStringList(
      _completedPrayersKey,
      _completedPrayers.toList()..sort(),
    );
    await prefs.setString(_prayerDateKey, dateKey);
  }

  static Future<void> recordQuranPageRead(
    int pageNumber, {
    DateTime? date,
  }) async {
    final readDate = date ?? DateTime.now();
    final dateKey = _dateKey(readDate);
    final prefs = await SharedPreferences.getInstance();
    await _ensureInitialized(readDate);
    await _resetForDateIfNeeded(prefs, dateKey);

    final normalizedPage = pageNumber.clamp(1, 604).toInt();
    final isNewPageToday = _quranPagesReadToday.add(normalizedPage);
    if (!isNewPageToday) return;

    if (_lastQuranReadDate != dateKey) {
      final yesterdayKey = _dateKey(
        DateTime(readDate.year, readDate.month, readDate.day)
            .subtract(const Duration(days: 1)),
      );
      _quranStreak = _lastQuranReadDate == yesterdayKey ? _quranStreak + 1 : 1;
      _lastQuranReadDate = dateKey;
    }

    await prefs.setStringList(
      _quranPagesKey,
      (_quranPagesReadToday.toList()..sort()).map((page) => '$page').toList(),
    );
    await prefs.setString(_quranDateKey, dateKey);
    await prefs.setInt(_quranStreakKey, _quranStreak);
    await prefs.setString(_quranLastReadDateKey, dateKey);
  }

  @visibleForTesting
  static Future<void> resetForTesting() async {
    _completedPrayers.clear();
    _quranPagesReadToday.clear();
    _quranStreak = 0;
    _lastQuranReadDate = null;
    _initialized = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prayerDateKey);
    await prefs.remove(_completedPrayersKey);
    await prefs.remove(_quranDateKey);
    await prefs.remove(_quranPagesKey);
    await prefs.remove(_quranStreakKey);
    await prefs.remove(_quranLastReadDateKey);
  }

  static String normalizePrayerName(String prayerName) {
    final trimmed = prayerName.trim().toLowerCase();
    for (final name in prayerNames) {
      if (name.toLowerCase() == trimmed) return name;
    }
    return prayerName.trim();
  }

  static Future<void> _ensureInitialized(DateTime date) async {
    if (_initialized) return;
    await initialize(now: date);
  }

  static Future<void> _resetForDateIfNeeded(
    SharedPreferences prefs,
    String dateKey,
  ) async {
    if (_prayerDate != dateKey) {
      _prayerDate = dateKey;
      _completedPrayers.clear();
      await prefs.setString(_prayerDateKey, dateKey);
      await prefs.setStringList(_completedPrayersKey, const <String>[]);
    }

    if (_quranDate != dateKey) {
      _quranDate = dateKey;
      _quranPagesReadToday.clear();
      _quranStreak = _activeStreakForDate(dateKey);
      await prefs.setString(_quranDateKey, dateKey);
      await prefs.setStringList(_quranPagesKey, const <String>[]);
      await prefs.setInt(_quranStreakKey, _quranStreak);
    }
  }

  static void _syncInMemoryForDate(String dateKey) {
    if (_prayerDate != dateKey) {
      _prayerDate = dateKey;
      _completedPrayers.clear();
    }
    if (_quranDate != dateKey) {
      _quranDate = dateKey;
      _quranPagesReadToday.clear();
      _quranStreak = _activeStreakForDate(dateKey);
    }
  }

  static int _activeStreakForDate(String dateKey) {
    final lastReadDate = _lastQuranReadDate;
    if (lastReadDate == null) return 0;
    if (lastReadDate == dateKey) return _quranStreak;
    if (lastReadDate == _previousDateKey(dateKey)) return _quranStreak;
    return 0;
  }

  static WorshipDaySnapshot _snapshotFor(String dateKey) {
    return WorshipDaySnapshot(
      dateKey: dateKey,
      completedPrayers: Set<String>.from(_completedPrayers),
      quranPagesRead: _quranPagesReadToday.length,
      quranStreak: _quranStreak,
    );
  }

  static String _dateKey(DateTime date) {
    final localDate = DateTime(date.year, date.month, date.day);
    return '${localDate.year.toString().padLeft(4, '0')}-'
        '${localDate.month.toString().padLeft(2, '0')}-'
        '${localDate.day.toString().padLeft(2, '0')}';
  }

  static String _previousDateKey(String dateKey) {
    final parts = dateKey.split('-').map(int.parse).toList(growable: false);
    final date = DateTime(parts[0], parts[1], parts[2]);
    return _dateKey(date.subtract(const Duration(days: 1)));
  }
}
