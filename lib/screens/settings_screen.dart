import 'package:flutter/material.dart';

import '../app_formatters.dart';
import '../app_theme.dart';
import '../services/app_preferences_service.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/prayer_service.dart';
import '../services/quran_service.dart';
import '../widgets/decorative_backdrop.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _hapticsEnabled;
  late bool _alertsEnabled;
  late AdhanAlertMode _adhanMode;
  late AsrCalculation _asrCalculation;
  late String _selectedFontId;
  late String _selectedReciterId;
  late Map<String, int> _prayerAdjustments;
  late Future<ReminderDiagnostics> _diagnosticsFuture;

  @override
  void initState() {
    super.initState();
    _syncState();
    _diagnosticsFuture = NotificationService.getReminderDiagnostics();
  }

  void _syncState() {
    _hapticsEnabled = AppPreferencesService.hapticsEnabled;
    _alertsEnabled = PrayerService.adhanAlertsEnabled;
    _adhanMode = PrayerService.adhanMode;
    _asrCalculation = PrayerService.asrCalculation;
    _selectedFontId = QuranService.selectedFontOption.id;
    _selectedReciterId = QuranService.selectedReciterOption.id;
    _prayerAdjustments = PrayerService.prayerAdjustments;
  }

  void _refreshDiagnostics() {
    _diagnosticsFuture = NotificationService.getReminderDiagnostics();
  }

  Future<void> _setHaptics(bool value) async {
    await AppPreferencesService.setHapticsEnabled(value);
    if (mounted) {
      setState(() => _hapticsEnabled = value);
    }
  }

  Future<void> _setAlerts(bool value) async {
    await PrayerService.setAdhanAlertsEnabled(value);
    if (mounted) {
      setState(() {
        _alertsEnabled = value;
        _refreshDiagnostics();
      });
    }
  }

  Future<void> _setAdhanMode(AdhanAlertMode mode) async {
    await PrayerService.setAdhanMode(mode);
    if (mounted) {
      setState(() {
        _adhanMode = mode;
        _refreshDiagnostics();
      });
    }
  }

  Future<void> _setAsrCalculation(AsrCalculation calculation) async {
    await PrayerService.setAsrCalculation(calculation);
    if (mounted) {
      setState(() {
        _asrCalculation = calculation;
        _refreshDiagnostics();
      });
    }
  }

  Future<void> _setPrayerAdjustment(String prayerName, int minutes) async {
    await PrayerService.setPrayerAdjustmentMinutes(prayerName, minutes);
    if (mounted) {
      setState(() {
        _prayerAdjustments = PrayerService.prayerAdjustments;
        _refreshDiagnostics();
      });
    }
  }

  Future<void> _resetPrayerAdjustments() async {
    await PrayerService.resetPrayerAdjustments();
    if (mounted) {
      setState(() {
        _prayerAdjustments = PrayerService.prayerAdjustments;
        _refreshDiagnostics();
      });
    }
  }

  Future<void> _setFont(String? fontId) async {
    if (fontId == null) return;
    await QuranService.setSelectedFont(fontId);
    if (mounted) {
      setState(() => _selectedFontId = fontId);
    }
  }

  Future<void> _setReciter(String? reciterId) async {
    if (reciterId == null) return;
    await QuranService.setSelectedReciter(reciterId);
    if (mounted) {
      setState(() => _selectedReciterId = reciterId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = QuranService.bookmarkedPages.length;

    return DecorativeBackdrop(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Settings',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tune recitation, alerts, and comfort preferences without clutter.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.slate,
                        ),
                  ),
                  const SizedBox(height: 20),
                  _buildSummaryCard(bookmarks),
                  const SizedBox(height: 16),
                  _buildReaderCard(),
                  const SizedBox(height: 16),
                  _buildAlertsCard(),
                  const SizedBox(height: 16),
                  _buildDiagnosticsCard(),
                  const SizedBox(height: 16),
                  _buildComfortCard(),
                  const SizedBox(height: 16),
                  _buildAboutCard(),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(int bookmarks) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.emerald.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child:
                      const Icon(Icons.tune_rounded, color: AppColors.emerald),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Companion Preferences',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Keep the app calm, personal, and useful.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                _StatPill(
                    label: 'Current Page',
                    value: '${QuranService.currentPage}'),
                const SizedBox(width: 10),
                _StatPill(label: 'Bookmarks', value: '$bookmarks'),
                const SizedBox(width: 10),
                _StatPill(
                  label: 'Alerts',
                  value: _alertsEnabled ? 'On' : 'Off',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReaderCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quran Reader', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Refine the reading surface, reciter, and resume flow.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              initialValue: _selectedFontId,
              decoration: const InputDecoration(labelText: 'Arabic font'),
              items: QuranService.fontOptions
                  .map(
                    (option) => DropdownMenuItem<String>(
                      value: option.id,
                      child: Text(option.label),
                    ),
                  )
                  .toList(),
              onChanged: _setFont,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _selectedReciterId,
              decoration: const InputDecoration(labelText: 'Preferred reciter'),
              items: QuranService.reciterOptions
                  .map(
                    (option) => DropdownMenuItem<String>(
                      value: option.id,
                      child: Text(option.name),
                    ),
                  )
                  .toList(),
              onChanged: _setReciter,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Prayer Alerts',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Choose a prayer-alert style that fits your day.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _alertsEnabled,
              onChanged: _setAlerts,
              title: const Text('Enable prayer alerts'),
              subtitle: Text(
                _alertsEnabled
                    ? 'Notifications and adhan reminders stay active.'
                    : 'Prayer alerts are currently silent.',
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<AdhanAlertMode>(
              showSelectedIcon: false,
              segments: PrayerService.adhanAlertOptions
                  .map(
                    (option) => ButtonSegment<AdhanAlertMode>(
                      value: option.mode,
                      label: Text(option.title),
                    ),
                  )
                  .toList(),
              selected: {_adhanMode},
              onSelectionChanged:
                  _alertsEnabled ? (value) => _setAdhanMode(value.first) : null,
            ),
            const SizedBox(height: 18),
            Text('Asr Time', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<AsrCalculation>(
              showSelectedIcon: false,
              segments: PrayerService.asrCalculationOptions
                  .map(
                    (option) => ButtonSegment<AsrCalculation>(
                      value: option.calculation,
                      label: Text(option.title),
                    ),
                  )
                  .toList(),
              selected: {_asrCalculation},
              onSelectionChanged: (value) => _setAsrCalculation(value.first),
            ),
            const SizedBox(height: 8),
            Text(
              PrayerService.asrCalculationOptions
                  .firstWhere(
                    (option) => option.calculation == _asrCalculation,
                    orElse: () => PrayerService.asrCalculationOptions.first,
                  )
                  .subtitle,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 18),
            _buildPrayerAdjustmentControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildPrayerAdjustmentControls() {
    final hasAdjustments =
        _prayerAdjustments.values.any((minutes) => minutes != 0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6DDCE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Manual time adjustments',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: hasAdjustments ? _resetPrayerAdjustments : null,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Reset'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Fine tune each prayer by up to 30 minutes when your local mosque or timetable differs.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          ...PrayerService.prayerNames.map((prayerName) {
            final minutes = _prayerAdjustments[prayerName] ?? 0;
            return _PrayerAdjustmentTile(
              prayerName: prayerName,
              minutes: minutes,
              onChanged: (value) => _setPrayerAdjustment(prayerName, value),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDiagnosticsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: FutureBuilder<ReminderDiagnostics>(
          future: _diagnosticsFuture,
          builder: (context, snapshot) {
            final diagnostics = snapshot.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Reminder Reliability',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh diagnostics',
                      onPressed: () => setState(_refreshDiagnostics),
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'A quick health check for prayer and Quran notifications.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                _DiagnosticRow(
                  icon: Icons.notifications_active_rounded,
                  label: 'Notifications',
                  value: _statusText(diagnostics?.notificationsEnabled),
                ),
                _DiagnosticRow(
                  icon: Icons.alarm_on_rounded,
                  label: 'Exact alarms',
                  value: _statusText(diagnostics?.exactAlarmsAllowed),
                ),
                _DiagnosticRow(
                  icon: Icons.schedule_rounded,
                  label: 'Timezone',
                  value: diagnostics?.localTimezoneName ??
                      NotificationService.localTimezoneName ??
                      'Pending',
                ),
                _DiagnosticRow(
                  icon: Icons.mosque_rounded,
                  label: 'Next prayer alert',
                  value: _nextPrayerAlertText(),
                ),
                _DiagnosticRow(
                  icon: Icons.menu_book_rounded,
                  label: 'Next Quran reminder',
                  value: _nextQuranReminderText(),
                ),
                _DiagnosticRow(
                  icon: Icons.pending_actions_rounded,
                  label: 'OS pending',
                  value: diagnostics == null
                      ? 'Checking'
                      : diagnostics.pluginReady
                          ? '${diagnostics.pendingPrayerAlertCount} prayer, '
                              '${diagnostics.pendingQuranReminderCount} Quran, '
                              '${diagnostics.pendingFridayReminderCount} Friday'
                          : 'Plugin not ready',
                ),
                _DiagnosticRow(
                  icon: Icons.my_location_rounded,
                  label: 'Saved location',
                  value: _locationStatusText(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _statusText(bool? value) {
    if (value == null) return 'Unknown';
    return value ? 'Ready' : 'Needs attention';
  }

  String _nextPrayerAlertText() {
    if (!_alertsEnabled) return 'Prayer alerts off';

    final prayerTimes = PrayerService.currentPrayerTimes?.getAllPrayerTimes();
    if (prayerTimes == null || prayerTimes.isEmpty) {
      return 'Prayer times pending';
    }

    final now = DateTime.now();
    final upcoming = prayerTimes
        .where(
            (prayer) => PrayerService.enabledPrayerAlerts[prayer.name] ?? true)
        .map(
          (prayer) => _ReminderCandidate(
            prayer.name,
            prayer.time.isAfter(now)
                ? prayer.time
                : prayer.time.add(const Duration(days: 1)),
          ),
        )
        .toList()
      ..sort((left, right) => left.time.compareTo(right.time));

    if (upcoming.isEmpty) return 'All prayer alerts off';
    final next = upcoming.first;
    return '${next.label} at ${AppFormatters.formatTime(next.time)}';
  }

  String _nextQuranReminderText() {
    final prayerTimes = PrayerService.currentPrayerTimes?.getAllPrayerTimes();
    if (prayerTimes == null || prayerTimes.isEmpty) {
      return 'Prayer times pending';
    }

    final now = DateTime.now();
    final upcoming = prayerTimes
        .map(
          (prayer) => _ReminderCandidate(
            prayer.name,
            NotificationService.nextPostPrayerQuranReminderTime(
              prayer.time,
              now: now,
            ),
          ),
        )
        .toList()
      ..sort((left, right) => left.time.compareTo(right.time));

    final next = upcoming.first;
    return '${next.label} at ${AppFormatters.formatTime(next.time)}';
  }

  String _locationStatusText() {
    final coordinates = LocationService.coordinates;
    if (coordinates == null) return 'Not saved yet';

    final updatedAt = LocationService.lastPositionUpdate;
    final recency = updatedAt == null
        ? 'saved'
        : 'saved ${_shortDurationAgo(DateTime.now().difference(updatedAt))} ago';
    return '${coordinates.latitude.toStringAsFixed(4)}, '
        '${coordinates.longitude.toStringAsFixed(4)} - $recency';
  }

  String _shortDurationAgo(Duration duration) {
    if (duration.inDays > 0) return '${duration.inDays}d';
    if (duration.inHours > 0) return '${duration.inHours}h';
    if (duration.inMinutes > 0) return '${duration.inMinutes}m';
    return 'now';
  }

  Widget _buildComfortCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Comfort', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Subtle feedback should support calmness, not distract from it.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _hapticsEnabled,
              onChanged: _setHaptics,
              title: const Text('Haptic feedback'),
              subtitle:
                  const Text('Used for tasbih taps and gentle confirmations.'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('This Build', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Current reading page: ${QuranService.currentPage}\n'
              'Preferred reciter: ${QuranService.selectedReciterOption.name}\n'
              'Updated: ${AppFormatters.formatDate(DateTime.now())}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE6DDCE)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(label, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _PrayerAdjustmentTile extends StatelessWidget {
  const _PrayerAdjustmentTile({
    required this.prayerName,
    required this.minutes,
    required this.onChanged,
  });

  final String prayerName;
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final label =
        minutes == 0 ? '0 min' : '${minutes > 0 ? '+' : ''}$minutes min';

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  prayerName,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Move $prayerName earlier',
                onPressed: minutes <= -PrayerService.maxPrayerAdjustmentMinutes
                    ? null
                    : () => onChanged(minutes - 1),
                icon: const Icon(Icons.remove_rounded),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 64,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Move $prayerName later',
                onPressed: minutes >= PrayerService.maxPrayerAdjustmentMinutes
                    ? null
                    : () => onChanged(minutes + 1),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
          Slider(
            min: -PrayerService.maxPrayerAdjustmentMinutes.toDouble(),
            max: PrayerService.maxPrayerAdjustmentMinutes.toDouble(),
            divisions: PrayerService.maxPrayerAdjustmentMinutes * 2,
            value: minutes.toDouble(),
            label: label,
            onChanged: (value) {
              final rounded = value.round();
              if (rounded != minutes) {
                onChanged(rounded);
              }
            },
          ),
          const Divider(height: 1),
        ],
      ),
    );
  }
}

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.emerald),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.slate,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReminderCandidate {
  const _ReminderCandidate(this.label, this.time);

  final String label;
  final DateTime time;
}
