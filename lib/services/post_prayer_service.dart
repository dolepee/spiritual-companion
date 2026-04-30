import 'dart:async';
import 'package:flutter/material.dart';
import '../services/quran_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_service.dart';
import '../screens/quran_screen.dart';

class PostPrayerService {
  static Timer? _checkTimer;
  static String? _lastPrayerNotified;
  static const Duration _quranDelay = Duration(minutes: 5);
  static const Duration _promptWindow = Duration(minutes: 2);

  static void initialize() {
    _startPostPrayerMonitoring();
  }

  static void _startPostPrayerMonitoring() {
    _checkTimer?.cancel();
    _checkTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      _checkPostPrayerTime();
    });
  }

  static void _checkPostPrayerTime() {
    final now = DateTime.now();

    final realPrayerTimes =
        PrayerService.currentPrayerTimes?.getAllPrayerTimes();

    if (realPrayerTimes != null) {
      for (final prayerInfo in realPrayerTimes) {
        final elapsed = now.difference(prayerInfo.time);
        final prayerStamp =
            '${prayerInfo.name}-${prayerInfo.time.year}-${prayerInfo.time.month}-${prayerInfo.time.day}';
        final inPromptWindow =
            elapsed >= _quranDelay && elapsed < _quranDelay + _promptWindow;

        if (inPromptWindow && _lastPrayerNotified != prayerStamp) {
          _showQuranPrompt(prayerInfo.name);
          _lastPrayerNotified = prayerStamp;
        }
      }
      return;
    }

    // Fallback to hardcoded times if prayer data unavailable
    final currentHour = now.hour;
    final currentMinute = now.minute;

    final fallbackPrayerTimes = {
      'Fajr': (5, 30),
      'Dhuhr': (13, 30),
      'Asr': (16, 30),
      'Maghrib': (19, 0),
      'Isha': (21, 0),
    };

    for (final entry in fallbackPrayerTimes.entries) {
      final prayerName = entry.key;
      final (hour, minute) = entry.value;

      if (currentHour == hour &&
          currentMinute >= minute + _quranDelay.inMinutes &&
          currentMinute <
              minute + _quranDelay.inMinutes + _promptWindow.inMinutes) {
        final prayerStamp = '$prayerName-${now.year}-${now.month}-${now.day}';
        if (_lastPrayerNotified != prayerStamp) {
          _showQuranPrompt(prayerName);
          _lastPrayerNotified = prayerStamp;
        }
      }
    }
  }

  static void _showQuranPrompt(String prayerName) {
    final nextPage = QuranService.getNextUnreadPage();

    NotificationService.showQuranReminder(
      nextPage,
      prayerName: prayerName,
    );
  }

  static void dispose() {
    _checkTimer?.cancel();
  }
}

class QuranPromptDialog extends StatelessWidget {
  final int pageNumber;
  final VoidCallback onMarkAsRead;
  final VoidCallback onDismiss;

  const QuranPromptDialog({
    super.key,
    required this.pageNumber,
    required this.onMarkAsRead,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(
            Icons.menu_book,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          const Text('Continue Reading Quran'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'After completing your prayer, continue your spiritual journey with the Holy Quran.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Next Page:',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                ),
                Text(
                  '$pageNumber',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Continue from where you left off and strengthen your connection with Allah\'s words.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onDismiss,
          child: const Text('Later'),
        ),
        ElevatedButton(
          onPressed: () {
            onMarkAsRead();
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const QuranScreen()),
            );
          },
          child: const Text('Open Quran'),
        ),
      ],
    );
  }
}
