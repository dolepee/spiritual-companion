import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/quran.dart';
import '../models/quran_insight.dart';
import '../services/quran_insight_service.dart';
import '../services/quran_service.dart';

enum _TafsirSource { muyassar, ibnKathir }

class QuranUnderstandingSheet extends StatefulWidget {
  const QuranUnderstandingSheet({
    super.key,
    required this.pageNumber,
    required this.ayahs,
    this.arabicFontFamily,
    this.initialAyah,
  });

  final int pageNumber;
  final List<Ayah> ayahs;
  final String? arabicFontFamily;
  final Ayah? initialAyah;

  @override
  State<QuranUnderstandingSheet> createState() =>
      _QuranUnderstandingSheetState();
}

class _QuranUnderstandingSheetState extends State<QuranUnderstandingSheet> {
  late Future<List<QuranAyahTranslation>> _translationsFuture;
  late List<Ayah> _displayAyahs;
  String? _selectedPanelKey;
  _TafsirSource? _selectedSource;
  Future<QuranTafsirEntry?>? _tafsirFuture;

  @override
  void initState() {
    super.initState();
    _displayAyahs = _prioritizeInitialAyah(widget.ayahs, widget.initialAyah);
    _translationsFuture =
        QuranInsightService.getEnglishTranslationsForAyahs(_displayAyahs);
  }

  static List<Ayah> _prioritizeInitialAyah(
    List<Ayah> ayahs,
    Ayah? initialAyah,
  ) {
    if (initialAyah == null) return ayahs;
    if (ayahs.isEmpty) return <Ayah>[initialAyah];

    final focusedKey = _verseKeyForAyah(initialAyah);
    final remaining = <Ayah>[];
    Ayah? focused;
    for (final ayah in ayahs) {
      if (_verseKeyForAyah(ayah) == focusedKey) {
        focused = ayah;
      } else {
        remaining.add(ayah);
      }
    }

    return <Ayah>[
      focused ?? initialAyah,
      ...remaining,
    ];
  }

  static String _verseKeyForAyah(Ayah ayah) {
    return '${ayah.surahNumber}:${ayah.numberInSurah}';
  }

  void _selectTafsir(Ayah ayah, _TafsirSource source) {
    final verseKey = _verseKeyForAyah(ayah);
    final panelKey = '$verseKey:${source.name}';
    setState(() {
      if (_selectedPanelKey == panelKey) {
        _selectedPanelKey = null;
        _selectedSource = null;
        _tafsirFuture = null;
        return;
      }
      _selectedPanelKey = panelKey;
      _selectedSource = source;
      _tafsirFuture = switch (source) {
        _TafsirSource.muyassar =>
          QuranInsightService.getArabicMuyassarTafsir(ayah),
        _TafsirSource.ibnKathir => QuranInsightService.getIbnKathirTafsir(ayah),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: maxHeight,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color(0xFFFFFCF5),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x26000000),
                  blurRadius: 28,
                  offset: Offset(0, -12),
                ),
              ],
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD8CCB8),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                _UnderstandingHeader(
                  pageNumber: widget.pageNumber,
                  initialAyah: widget.initialAyah,
                  initialAyahPrioritized:
                      widget.initialAyah != null && _displayAyahs.length > 1,
                ),
                Expanded(
                  child: FutureBuilder<List<QuranAyahTranslation>>(
                    future: _translationsFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return _UnderstandingError(
                          message:
                              'Translation and tafsir references could not load. Try restarting the app.',
                          onRetry: () {
                            setState(() {
                              _translationsFuture = QuranInsightService
                                  .getEnglishTranslationsForAyahs(
                                      _displayAyahs);
                            });
                          },
                        );
                      }

                      final translationsByVerseKey = <String, String>{
                        for (final item
                            in snapshot.data ?? const <QuranAyahTranslation>[])
                          item.verseKey: item.text,
                      };
                      final focusedKey = widget.initialAyah == null
                          ? null
                          : _verseKeyForAyah(widget.initialAyah!);

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                        itemCount: _displayAyahs.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final ayah = _displayAyahs[index];
                          final verseKey = _verseKeyForAyah(ayah);
                          return _AyahUnderstandingTile(
                            ayah: ayah,
                            arabicFontFamily: widget.arabicFontFamily,
                            translation: translationsByVerseKey[verseKey],
                            focused: focusedKey == verseKey,
                            selectedSource: _selectedPanelKey != null &&
                                    _selectedPanelKey!.startsWith('$verseKey:')
                                ? _selectedSource
                                : null,
                            tafsirFuture: _selectedPanelKey != null &&
                                    _selectedPanelKey!.startsWith('$verseKey:')
                                ? _tafsirFuture
                                : null,
                            onArabicTafsirPressed: () =>
                                _selectTafsir(ayah, _TafsirSource.muyassar),
                            onIbnKathirPressed: () =>
                                _selectTafsir(ayah, _TafsirSource.ibnKathir),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnderstandingHeader extends StatelessWidget {
  const _UnderstandingHeader({
    required this.pageNumber,
    required this.initialAyah,
    required this.initialAyahPrioritized,
  });

  final int pageNumber;
  final Ayah? initialAyah;
  final bool initialAyahPrioritized;

  @override
  Widget build(BuildContext context) {
    final surahLabel = QuranService.getSurahNamesForPage(pageNumber);
    final focusedAyah = initialAyah;
    final title = focusedAyah == null
        ? 'Page $pageNumber'
        : '${QuranService.getSurahName(focusedAyah.surahNumber)} ${focusedAyah.numberInSurah}';
    final subtitlePrefix = focusedAyah == null
        ? surahLabel
        : initialAyahPrioritized
            ? 'Selected ayah shown first - page $pageNumber'
            : 'Page $pageNumber';
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.emerald.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.translate_rounded,
              color: AppColors.emerald,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$subtitlePrefix - Saheeh translation - Tafsir Muyassar - Ibn Kathir',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.slate,
                      ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

class _AyahUnderstandingTile extends StatelessWidget {
  const _AyahUnderstandingTile({
    required this.ayah,
    required this.arabicFontFamily,
    required this.translation,
    required this.focused,
    required this.selectedSource,
    required this.tafsirFuture,
    required this.onArabicTafsirPressed,
    required this.onIbnKathirPressed,
  });

  final Ayah ayah;
  final String? arabicFontFamily;
  final String? translation;
  final bool focused;
  final _TafsirSource? selectedSource;
  final Future<QuranTafsirEntry?>? tafsirFuture;
  final VoidCallback onArabicTafsirPressed;
  final VoidCallback onIbnKathirPressed;

  @override
  Widget build(BuildContext context) {
    final surahName = QuranService.getSurahName(ayah.surahNumber);
    final selected = selectedSource != null;
    final active = selected || focused;
    final backgroundColor = selected
        ? AppColors.emerald.withValues(alpha: 0.075)
        : focused
            ? AppColors.gold.withValues(alpha: 0.12)
            : const Color(0xFFF8F0E3);
    final borderColor = selected
        ? AppColors.emerald.withValues(alpha: 0.28)
        : focused
            ? AppColors.gold.withValues(alpha: 0.36)
            : const Color(0xFFE7DCCA);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$surahName ${ayah.numberInSurah}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: active ? AppColors.emerald : AppColors.ink,
                      ),
                ),
              ),
              if (focused) ...[
                const SizedBox(width: 8),
                const _InlinePill(label: 'Selected ayah'),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ayah.text,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontFamily: arabicFontFamily ?? 'Amiri',
                  fontSize: 24,
                  height: 1.8,
                  color: AppColors.ink,
                ),
          ),
          const SizedBox(height: 12),
          Text(
            translation ?? 'Translation unavailable for this ayah.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.slate,
                  height: 1.45,
                ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: onArabicTafsirPressed,
                icon: Icon(
                  selectedSource == _TafsirSource.muyassar
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.subject_rounded,
                  size: 18,
                ),
                label: const Text('Arabic tafsir'),
              ),
              TextButton.icon(
                onPressed: onIbnKathirPressed,
                icon: Icon(
                  selectedSource == _TafsirSource.ibnKathir
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.menu_book_rounded,
                  size: 18,
                ),
                label: const Text('Ibn Kathir'),
              ),
            ],
          ),
          if (selected && tafsirFuture != null) ...[
            const SizedBox(height: 14),
            _TafsirPanel(future: tafsirFuture!),
          ],
        ],
      ),
    );
  }
}

class _TafsirPanel extends StatelessWidget {
  const _TafsirPanel({required this.future});

  final Future<QuranTafsirEntry?> future;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuranTafsirEntry?>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return const _InlineNotice(
            icon: Icons.wifi_off_rounded,
            text: 'Tafsir could not load right now.',
          );
        }

        final tafsir = snapshot.data;
        if (tafsir == null) {
          return const _InlineNotice(
            icon: Icons.info_outline_rounded,
            text: 'No Ibn Kathir tafsir was found for this ayah.',
          );
        }

        return DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFCF5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE4D7C4)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 18,
                      color: AppColors.emerald,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tafsir.author,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                      ),
                    ),
                  ],
                ),
                if (tafsir.groupVerse != null &&
                    tafsir.groupVerse!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    tafsir.groupVerse!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.slate,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
                if (tafsir.sourceLabel.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    tafsir.sourceLabel,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.slate,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  tafsir.content,
                  textDirection:
                      tafsir.isRtl ? TextDirection.rtl : TextDirection.ltr,
                  textAlign: tafsir.isRtl ? TextAlign.right : TextAlign.left,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.5,
                        color: AppColors.ink,
                      ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UnderstandingError extends StatelessWidget {
  const _UnderstandingError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: AppColors.slate,
              size: 32,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.slate,
                  ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InlinePill extends StatelessWidget {
  const _InlinePill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.white.withValues(alpha: 0.74),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE4D7C4)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.emerald,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE4D7C4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.slate),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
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
