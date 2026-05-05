import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/quran.dart';
import '../services/quran_insight_service.dart';
import '../services/quran_service.dart';
import 'quran_understanding_sheet.dart';

class QuranLibrarySheet extends StatefulWidget {
  const QuranLibrarySheet({
    super.key,
    required this.currentPage,
    required this.onSelectPage,
    required this.selectedFontId,
    required this.selectedReciterId,
    required this.onChangeFont,
    required this.onChangeReciter,
    required this.tajweedEnabled,
    required this.onChangeTajweed,
  });

  final int currentPage;
  final void Function(int pageNumber, {int? focusSurahNumber}) onSelectPage;
  final String selectedFontId;
  final String selectedReciterId;
  final ValueChanged<String?> onChangeFont;
  final ValueChanged<String?> onChangeReciter;
  final bool tajweedEnabled;
  final ValueChanged<bool> onChangeTajweed;

  @override
  State<QuranLibrarySheet> createState() => _QuranLibrarySheetState();
}

class _QuranLibrarySheetState extends State<QuranLibrarySheet> {
  late final TextEditingController _pageController;
  late final TextEditingController _searchController;
  late bool _tajweedEnabled;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _pageController =
        TextEditingController(text: widget.currentPage.toString());
    _searchController = TextEditingController();
    _tajweedEnabled = widget.tajweedEnabled;
  }

  @override
  void didUpdateWidget(covariant QuranLibrarySheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tajweedEnabled != widget.tajweedEnabled) {
      _tajweedEnabled = widget.tajweedEnabled;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _selectPage(int pageNumber) {
    widget.onSelectPage(pageNumber);
    Navigator.of(context).pop();
  }

  void _selectSurahStart(Surah surah) {
    widget.onSelectPage(
      QuranService.getFirstPageForSurah(surah.number),
      focusSurahNumber: surah.number,
    );
    Navigator.of(context).pop();
  }

  void _jumpToPage() {
    final requestedPage = int.tryParse(_pageController.text.trim());
    if (requestedPage == null) return;
    final boundedPage = requestedPage.clamp(1, QuranService.getTotalPages());
    _selectPage(boundedPage);
  }

  Future<void> _toggleSavedAyah(Ayah ayah) async {
    await QuranService.toggleSavedAyah(ayah);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _openAyahUnderstanding(Ayah ayah) async {
    final pageAyahs = QuranService.getAyahsForPage(ayah.page);
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return QuranUnderstandingSheet(
          pageNumber: ayah.page,
          ayahs: pageAyahs.isEmpty ? <Ayah>[ayah] : pageAyahs,
          arabicFontFamily: QuranService.selectedFontOption.fontFamily,
          initialAyah: ayah,
        );
      },
    );
  }

  Future<void> _editAyahNote(Ayah ayah, Surah surah) async {
    final noteController =
        TextEditingController(text: QuranService.getAyahNote(ayah));
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0D5C2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '${surah.englishName} ${ayah.numberInSurah}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    minLines: 3,
                    maxLines: 6,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(
                      labelText: 'Reflection note',
                      hintText: 'Write a short note',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            noteController.clear();
                            Navigator.of(context).pop(true);
                          },
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: const Text('Clear'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.of(context).pop(true),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Save'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (saved == true) {
      await QuranService.setAyahNote(ayah, noteController.text);
      if (!mounted) return;
      setState(() {});
    }
    noteController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = QuranService.bookmarkedPages.toList()..sort();
    final savedAyahs = QuranService.getSavedAyahs();

    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.92,
        child: DefaultTabController(
          length: 5,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            decoration: const BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0D5C2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Manage your reading',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Jump quickly, revisit bookmarks, or adjust the reader without leaving the mushaf.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _selectPage(widget.currentPage),
                      icon: const Icon(Icons.history_rounded),
                      label: const Text('Last read'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _LibraryPill(label: 'Page ${widget.currentPage}'),
                    _LibraryPill(
                      label:
                          'Juz ${QuranService.getJuzForPage(widget.currentPage) ?? '-'}',
                    ),
                    _LibraryPill(label: '${bookmarks.length} bookmarks'),
                    _LibraryPill(label: '${savedAyahs.length} ayahs saved'),
                    _LibraryPill(
                        label: QuranService.selectedReciterOption.name),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pageController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Jump to page',
                          hintText: '1 - 604',
                        ),
                        onSubmitted: (_) => _jumpToPage(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      onPressed: _jumpToPage,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Open'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: 'Search'),
                    Tab(text: 'Surahs'),
                    Tab(text: 'Juz'),
                    Tab(text: 'Saved'),
                    Tab(text: 'Reader'),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildSearchPane(context),
                      _buildSurahList(context),
                      _buildJuzList(context),
                      _buildSavedList(context, bookmarks, savedAyahs),
                      _buildReaderPane(context),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchPane(BuildContext context) {
    final results = QuranService.searchAyahs(_searchQuery);
    final hasQuery = _searchQuery.trim().isNotEmpty;

    return Column(
      children: [
        TextField(
          controller: _searchController,
          decoration: const InputDecoration(
            labelText: 'Search Quran',
            prefixIcon: Icon(Icons.search_rounded),
          ),
          onChanged: (value) => setState(() => _searchQuery = value),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: !hasQuery
              ? const _LibraryEmptyState(
                  icon: Icons.search_rounded,
                  title: 'Search the Quran',
                  message: 'Find ayahs by Arabic text, surah, page, or verse.',
                )
              : results.isEmpty
                  ? const _LibraryEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No matches',
                      message: 'Try another word or verse reference.',
                    )
                  : ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final result = results[index];
                        return _buildAyahResultTile(
                          context,
                          ayah: result.ayah,
                          surah: result.surah,
                          trailingLabel: 'Page ${result.page}',
                          matchLabel: result.matchLabel,
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildReaderPane(BuildContext context) {
    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reader settings',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Keep the page full and adjust only what affects reading comfort.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<String>(
                initialValue: widget.selectedFontId,
                decoration: const InputDecoration(labelText: 'Arabic font'),
                items: QuranService.fontOptions
                    .map(
                      (option) => DropdownMenuItem<String>(
                        value: option.id,
                        child: Text(option.label),
                      ),
                    )
                    .toList(),
                onChanged: widget.onChangeFont,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: widget.selectedReciterId,
                decoration: const InputDecoration(labelText: 'Reciter'),
                items: QuranService.reciterOptions
                    .map(
                      (option) => DropdownMenuItem<String>(
                        value: option.id,
                        child: Text(option.name),
                      ),
                    )
                    .toList(),
                onChanged: widget.onChangeReciter,
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.palette_rounded),
                title: const Text('Color-coded tajweed'),
                subtitle: const Text(
                  'Show pronunciation rule colors directly inside ayahs.',
                ),
                value: _tajweedEnabled,
                onChanged: (enabled) {
                  setState(() => _tajweedEnabled = enabled);
                  widget.onChangeTajweed(enabled);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quick return points',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                onPressed: () => _selectPage(widget.currentPage),
                icon: const Icon(Icons.history_rounded),
                label: Text('Resume page ${widget.currentPage}'),
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () {
                  final kahf = QuranService.getSurahByNumber(18);
                  if (kahf == null) return;
                  _selectSurahStart(kahf);
                },
                icon: const Icon(Icons.calendar_today_rounded),
                label: const Text('Friday Al-Kahf'),
              ),
              if (QuranService.bookmarkedPages.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: (QuranService.bookmarkedPages.toList()..sort())
                      .take(6)
                      .map(
                        (page) => ActionChip(
                          label: Text('Page $page'),
                          onPressed: () => _selectPage(page),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSurahList(BuildContext context) {
    final surahs = QuranService.allSurahs;
    return ListView.separated(
      itemCount: surahs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final surah = surahs[index];
        final page = QuranService.getFirstPageForSurah(surah.number);
        return Material(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: () => _selectSurahStart(surah),
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      surah.number.toString(),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.emerald,
                          ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          surah.englishName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${surah.englishNameTranslation} • ${surah.revelationType}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _LibraryPill(label: '${surah.numberOfAyahs} ayahs'),
                            _LibraryPill(label: 'Page $page'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    surah.name,
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: AppColors.emerald,
                        ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildJuzList(BuildContext context) {
    return ListView.separated(
      itemCount: 30,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final juz = index + 1;
        final page = QuranService.getFirstPageForJuz(juz);
        final label = QuranService.getSurahNamesForPage(page);
        return Material(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: () => _selectPage(page),
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      juz.toString(),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.gold,
                          ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Juz $juz',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  _LibraryPill(label: 'Page $page'),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSavedList(
    BuildContext context,
    List<int> bookmarks,
    List<SavedAyahEntry> savedAyahs,
  ) {
    if (bookmarks.isEmpty && savedAyahs.isEmpty) {
      return const _LibraryEmptyState(
        icon: Icons.bookmark_border_rounded,
        title: 'No saved Quran items yet',
        message: 'Saved pages, ayahs, and notes appear here.',
      );
    }

    return ListView(
      children: [
        if (bookmarks.isNotEmpty) ...[
          _SavedSectionHeading(
            title: 'Page bookmarks',
            count: bookmarks.length,
          ),
          const SizedBox(height: 10),
          ...bookmarks.map((page) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildPageBookmarkTile(context, page),
              )),
          const SizedBox(height: 8),
        ],
        if (savedAyahs.isNotEmpty) ...[
          _SavedSectionHeading(
            title: 'Saved ayahs',
            count: savedAyahs.length,
          ),
          const SizedBox(height: 10),
          ...savedAyahs.map((entry) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildAyahResultTile(
                  context,
                  ayah: entry.ayah,
                  surah: entry.surah,
                  trailingLabel: entry.note.isEmpty ? 'Saved' : 'Note',
                  note: entry.note,
                ),
              )),
        ],
      ],
    );
  }

  Widget _buildPageBookmarkTile(BuildContext context, int page) {
    return Material(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: () => _selectPage(page),
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.bookmark_rounded, color: AppColors.emerald),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Page $page',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      QuranService.getSurahNamesForPage(page),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              _LibraryPill(
                label: 'Juz ${QuranService.getJuzForPage(page) ?? '-'}',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAyahResultTile(
    BuildContext context, {
    required Ayah ayah,
    required Surah surah,
    required String trailingLabel,
    String? matchLabel,
    String note = '',
  }) {
    final saved = QuranService.isAyahSaved(ayah);
    final noteText = note.isEmpty ? QuranService.getAyahNote(ayah) : note;
    final translation = QuranInsightService.getCachedEnglishTranslation(ayah);

    return Material(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: () => _selectPage(ayah.page),
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${surah.englishName} ${ayah.numberInSurah}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  _LibraryPill(label: trailingLabel),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                ayah.text.replaceFirst('\ufeff', ''),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontFamily: QuranService.selectedFontOption.fontFamily,
                      height: 1.7,
                    ),
              ),
              if (translation != null && translation.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  translation,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.slate,
                        height: 1.42,
                      ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _LibraryPill(label: 'Page ${ayah.page}'),
                  _LibraryPill(label: 'Juz ${ayah.juz}'),
                  if (matchLabel != null) _LibraryPill(label: matchLabel),
                ],
              ),
              if (noteText.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.70),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    noteText,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.ink,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _toggleSavedAyah(ayah),
                    icon: Icon(
                      saved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                    ),
                    label: Text(saved ? 'Saved' : 'Save ayah'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _openAyahUnderstanding(ayah),
                    icon: const Icon(Icons.translate_rounded),
                    label: const Text('Tafsir'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _editAyahNote(ayah, surah),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text('Note'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedSectionHeading extends StatelessWidget {
  const _SavedSectionHeading({
    required this.title,
    required this.count,
  });

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        _LibraryPill(label: '$count'),
      ],
    );
  }
}

class _LibraryEmptyState extends StatelessWidget {
  const _LibraryEmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 40,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LibraryPill extends StatelessWidget {
  const _LibraryPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE8DCC8)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppColors.ink,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
