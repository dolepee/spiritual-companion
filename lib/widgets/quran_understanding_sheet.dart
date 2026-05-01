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
  });

  final int pageNumber;
  final List<Ayah> ayahs;
  final String? arabicFontFamily;

  @override
  State<QuranUnderstandingSheet> createState() =>
      _QuranUnderstandingSheetState();
}

class _QuranUnderstandingSheetState extends State<QuranUnderstandingSheet> {
  late Future<List<QuranAyahTranslation>> _translationsFuture;
  String? _selectedPanelKey;
  _TafsirSource? _selectedSource;
  Future<QuranTafsirEntry?>? _tafsirFuture;

  @override
  void initState() {
    super.initState();
    _translationsFuture =
        QuranInsightService.getEnglishTranslationsForAyahs(widget.ayahs);
  }

  void _selectTafsir(Ayah ayah, _TafsirSource source) {
    final verseKey = '${ayah.surahNumber}:${ayah.numberInSurah}';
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
                _UnderstandingHeader(pageNumber: widget.pageNumber),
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
                                  .getEnglishTranslationsForAyahs(widget.ayahs);
                            });
                          },
                        );
                      }

                      final translationsByVerseKey = <String, String>{
                        for (final item
                            in snapshot.data ?? const <QuranAyahTranslation>[])
                          item.verseKey: item.text,
                      };

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                        itemCount: widget.ayahs.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final ayah = widget.ayahs[index];
                          final verseKey =
                              '${ayah.surahNumber}:${ayah.numberInSurah}';
                          return _AyahUnderstandingTile(
                            ayah: ayah,
                            arabicFontFamily: widget.arabicFontFamily,
                            translation: translationsByVerseKey[verseKey],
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
  const _UnderstandingHeader({required this.pageNumber});

  final int pageNumber;

  @override
  Widget build(BuildContext context) {
    final surahLabel = QuranService.getSurahNamesForPage(pageNumber);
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
                  'Page $pageNumber',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$surahLabel - Saheeh translation - Tafsir Muyassar - Ibn Kathir',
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
    required this.selectedSource,
    required this.tafsirFuture,
    required this.onArabicTafsirPressed,
    required this.onIbnKathirPressed,
  });

  final Ayah ayah;
  final String? arabicFontFamily;
  final String? translation;
  final _TafsirSource? selectedSource;
  final Future<QuranTafsirEntry?>? tafsirFuture;
  final VoidCallback onArabicTafsirPressed;
  final VoidCallback onIbnKathirPressed;

  @override
  Widget build(BuildContext context) {
    final surahName = QuranService.getSurahName(ayah.surahNumber);
    final selected = selectedSource != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: selected
            ? AppColors.emerald.withValues(alpha: 0.075)
            : const Color(0xFFF8F0E3),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected
              ? AppColors.emerald.withValues(alpha: 0.28)
              : const Color(0xFFE7DCCA),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '$surahName ${ayah.numberInSurah}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.emerald,
                    ),
              ),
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
