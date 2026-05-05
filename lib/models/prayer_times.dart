import 'package:adhan/adhan.dart';

class PrayerTimeInfo {
  final Prayer prayer;
  final DateTime time;
  final String name;
  final bool isNext;
  final bool isCurrent;

  PrayerTimeInfo({
    required this.prayer,
    required this.time,
    required this.name,
    required this.isNext,
    this.isCurrent = false,
  });
}

class PrayerTimesData {
  final PrayerTimes prayerTimes;
  final DateTime date;
  final Coordinates coordinates;
  final Map<Prayer, Duration> prayerAdjustments;

  PrayerTimesData({
    required this.prayerTimes,
    required this.date,
    required this.coordinates,
    this.prayerAdjustments = const <Prayer, Duration>{},
  });

  static const List<Prayer> _obligatoryPrayers = <Prayer>[
    Prayer.fajr,
    Prayer.dhuhr,
    Prayer.asr,
    Prayer.maghrib,
    Prayer.isha,
  ];

  static const Map<Prayer, String> _prayerNames = <Prayer, String>{
    Prayer.fajr: 'Fajr',
    Prayer.dhuhr: 'Dhuhr',
    Prayer.asr: 'Asr',
    Prayer.maghrib: 'Maghrib',
    Prayer.isha: 'Isha',
  };

  List<PrayerTimeInfo> getAllPrayerTimes({DateTime? now}) {
    final reference = now ?? DateTime.now();
    final nextPrayer = getNextPrayer(now: reference);
    final currentPrayer = getCurrentPrayer(now: reference);

    return _obligatoryPrayers.map((prayer) {
      final prayerTime =
          _adjustedTimeForPrayer(prayerTimes, prayer) ?? reference;
      final matchesNextPrayer = nextPrayer != null &&
          nextPrayer.prayer == prayer &&
          _isSameMoment(nextPrayer.time, prayerTime);
      final matchesCurrentPrayer = currentPrayer != null &&
          currentPrayer.prayer == prayer &&
          _isSameMoment(currentPrayer.time, prayerTime);
      return PrayerTimeInfo(
        prayer: prayer,
        time: prayerTime,
        name: _prayerNames[prayer] ?? 'Prayer',
        isNext: matchesNextPrayer,
        isCurrent: matchesCurrentPrayer,
      );
    }).toList(growable: false);
  }

  PrayerTimeInfo? getCurrentPrayer({DateTime? now}) {
    final reference = now ?? DateTime.now();
    final candidates = _adjustedCandidatesAround(reference)
        .where((candidate) => !candidate.time.isAfter(reference))
        .toList(growable: false);
    if (candidates.isEmpty) return null;
    return candidates.last.toPrayerTimeInfo(isCurrent: true);
  }

  PrayerTimeInfo? getNextPrayer({DateTime? now}) {
    final reference = now ?? DateTime.now();
    final candidates = _adjustedCandidatesAround(reference)
        .where((candidate) => candidate.time.isAfter(reference))
        .toList(growable: false);
    if (candidates.isEmpty) return null;
    return candidates.first.toPrayerTimeInfo(isNext: true);
  }

  Duration timeUntilNextPrayer({DateTime? now}) {
    final reference = now ?? DateTime.now();
    final nextPrayer = getNextPrayer(now: reference);
    if (nextPrayer == null) return Duration.zero;
    return nextPrayer.time.difference(reference);
  }

  DateTime? _adjustedTimeForPrayer(PrayerTimes times, Prayer prayer) {
    final time = times.timeForPrayer(prayer);
    if (time == null) return null;
    return time.add(prayerAdjustments[prayer] ?? Duration.zero);
  }

  List<_AdjustedPrayerCandidate> _adjustedCandidatesAround(
    DateTime reference,
  ) {
    final referenceDay =
        DateTime(reference.year, reference.month, reference.day);
    final candidates = <_AdjustedPrayerCandidate>[];

    for (final dayOffset in const <int>[-1, 0, 1]) {
      final day = referenceDay.add(Duration(days: dayOffset));
      final times = PrayerTimes(
        coordinates,
        DateComponents.from(day),
        prayerTimes.calculationParameters,
      );

      for (final prayer in _obligatoryPrayers) {
        final adjustedTime = _adjustedTimeForPrayer(times, prayer);
        if (adjustedTime == null) continue;
        candidates.add(
          _AdjustedPrayerCandidate(
            prayer: prayer,
            time: adjustedTime,
            name: _prayerNames[prayer] ?? 'Prayer',
          ),
        );
      }
    }

    candidates.sort((left, right) => left.time.compareTo(right.time));
    return candidates;
  }

  bool _isSameMoment(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day &&
        left.hour == right.hour &&
        left.minute == right.minute;
  }
}

class _AdjustedPrayerCandidate {
  const _AdjustedPrayerCandidate({
    required this.prayer,
    required this.time,
    required this.name,
  });

  final Prayer prayer;
  final DateTime time;
  final String name;

  PrayerTimeInfo toPrayerTimeInfo({
    bool isNext = false,
    bool isCurrent = false,
  }) {
    return PrayerTimeInfo(
      prayer: prayer,
      time: time,
      name: name,
      isNext: isNext,
      isCurrent: isCurrent,
    );
  }
}
