import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../app_theme.dart';
import '../models/quran.dart';
import '../services/quran_service.dart';
import '../widgets/quran_page_viewer.dart';
import '../widgets/quran_tajweed_styles.dart';
import '../widgets/quran_understanding_sheet.dart';
import '../widgets/surah_list.dart';

class QuranScreen extends StatefulWidget {
  const QuranScreen({
    super.key,
    this.initialSurah,
    this.initialPage,
    this.postPrayerPrayerName,
    this.onExitReader,
  });

  final Surah? initialSurah;
  final int? initialPage;
  final String? postPrayerPrayerName;
  final VoidCallback? onExitReader;

  @override
  State<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends State<QuranScreen> {
  static const Duration _chromeDuration = Duration(milliseconds: 260);
  static const double _visibleHorizontalInset = 4;
  static const double _immersiveHorizontalInset = 0;
  static const Object _preserveSurahFocus = Object();

  late final PageController _pageController;

  int _currentPage = 1;
  String _selectedFontId = QuranService.selectedFontOption.id;
  String _selectedReciterId = QuranService.selectedReciterOption.id;
  bool _audioBusy = false;
  bool _isAudioPlaying = QuranService.isAudioPlaying;
  bool _isChromeVisible = true;
  bool _tajweedEnabled = QuranService.isTajweedEnabled;
  bool _showPageFlash = false;
  bool _postPrayerPageCompleted = false;
  int? _playingSurah = QuranService.playingSurah;
  int? _focusSurahNumber;
  Duration _audioPosition = QuranService.currentAudioPosition;
  Duration _audioDuration = QuranService.currentAudioDuration ?? Duration.zero;
  double? _scrubbingPageValue;

  StreamSubscription<PlayerState>? _playerStateSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration?>? _durationSubscription;
  Timer? _autoHideTimer;
  Timer? _pageFlashTimer;

  @override
  void initState() {
    super.initState();
    _currentPage = _resolveInitialPage();
    _focusSurahNumber = widget.initialSurah?.number;
    _pageController = PageController(
      initialPage: _currentPage - 1,
      viewportFraction: 1,
    );
    QuranService.setReaderChromeVisible(true);
    _applySystemUi(true);
    _syncFromService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scheduleAutoHide();
    });
    _playerStateSubscription = QuranService.playerStateStream.listen((_) {
      if (!mounted) return;
      setState(_syncFromService);
    });
    _positionSubscription = QuranService.positionStream.listen((position) {
      if (!mounted) return;
      setState(() => _audioPosition = position);
    });
    _durationSubscription = QuranService.durationStream.listen((duration) {
      if (!mounted) return;
      setState(() => _audioDuration = duration ?? Duration.zero);
    });
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    _pageFlashTimer?.cancel();
    _applySystemUi(true);
    QuranService.setReaderChromeVisible(true);
    _playerStateSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _syncFromService() {
    _isAudioPlaying = QuranService.isAudioPlaying;
    _playingSurah = QuranService.playingSurah;
    _selectedFontId = QuranService.selectedFontOption.id;
    _selectedReciterId = QuranService.selectedReciterOption.id;
    _tajweedEnabled = QuranService.isTajweedEnabled;
    _audioPosition = QuranService.currentAudioPosition;
    _audioDuration = QuranService.currentAudioDuration ?? Duration.zero;
  }

  int _resolveInitialPage() {
    final requestedPage = widget.initialPage;
    if (requestedPage != null) {
      return requestedPage.clamp(1, QuranService.getTotalPages());
    }

    return widget.initialSurah?.ayahs.first.page ?? QuranService.currentPage;
  }

  void _applySystemUi(bool chromeVisible) {
    SystemChrome.setEnabledSystemUIMode(
      chromeVisible ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
    );
  }

  void _scheduleAutoHide() {
    _autoHideTimer?.cancel();
    _autoHideTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted || !_isChromeVisible) return;
      _setChromeVisible(false);
    });
  }

  void _showPageContextFlash() {
    _pageFlashTimer?.cancel();
    if (!_showPageFlash) {
      setState(() => _showPageFlash = true);
    }
    _pageFlashTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() => _showPageFlash = false);
    });
  }

  void _setChromeVisible(bool visible, {bool autoHide = false}) {
    if (_isChromeVisible == visible) return;
    _autoHideTimer?.cancel();
    setState(() => _isChromeVisible = visible);
    QuranService.setReaderChromeVisible(visible);
    _applySystemUi(visible);
    if (visible && autoHide) {
      _scheduleAutoHide();
    }
  }

  void _toggleChrome() {
    if (_isChromeVisible) {
      _setChromeVisible(false);
      return;
    }
    _setChromeVisible(true, autoHide: true);
  }

  Future<void> _handlePageChanged(int index) async {
    final nextPage = index + 1;
    final focusedSurah = _focusSurahNumber;
    setState(() {
      _currentPage = nextPage;
      _scrubbingPageValue = null;
      if (focusedSurah != null &&
          QuranService.getAyahsForPage(
            nextPage,
            focusSurahNumber: focusedSurah,
          ).every((ayah) => ayah.surahNumber != focusedSurah)) {
        _focusSurahNumber = null;
      }
    });
    await QuranService.saveReadingProgress(nextPage);
    if (_isChromeVisible) {
      _scheduleAutoHide();
    } else {
      _showPageContextFlash();
    }
  }

  Future<void> _jumpToPage(
    int pageNumber, {
    Object? focusSurahNumber = _preserveSurahFocus,
  }) async {
    final boundedPage = pageNumber.clamp(1, QuranService.getTotalPages());
    setState(() {
      _currentPage = boundedPage;
      if (focusSurahNumber != _preserveSurahFocus) {
        _focusSurahNumber = focusSurahNumber as int?;
      }
    });
    await _pageController.animateToPage(
      boundedPage - 1,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
    await QuranService.jumpToPage(boundedPage);
  }

  Future<void> _toggleBookmark() async {
    await QuranService.toggleBookmark(_currentPage);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          QuranService.isBookmarked(_currentPage)
              ? 'Page $_currentPage bookmarked'
              : 'Bookmark removed from page $_currentPage',
        ),
      ),
    );
  }

  Future<void> _toggleAudio() async {
    final surahNumber = QuranService.getPrimarySurahForPage(
      _currentPage,
      focusSurahNumber: _focusSurahNumber,
    );
    if (surahNumber == null) return;

    setState(() => _audioBusy = true);
    try {
      await QuranService.playSurahAudio(surahNumber);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Unable to stream this reciter now. Check your connection and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _audioBusy = false;
          _syncFromService();
        });
      }
    }
  }

  Future<void> _stopAudio() async {
    setState(() => _audioBusy = true);
    await QuranService.stopAudio();
    if (!mounted) return;
    setState(() {
      _audioBusy = false;
      _syncFromService();
    });
  }

  Future<void> _seekAudio(double value) async {
    await QuranService.seekAudio(Duration(milliseconds: value.round()));
  }

  Future<void> _changeFont(String? fontId) async {
    if (fontId == null) return;
    await QuranService.setSelectedFont(fontId);
    if (!mounted) return;
    setState(_syncFromService);
  }

  Future<void> _changeReciter(String? reciterId) async {
    if (reciterId == null) return;
    await QuranService.stopAudio();
    await QuranService.setSelectedReciter(reciterId);
    if (!mounted) return;
    setState(_syncFromService);
  }

  Future<void> _setTajweedEnabled(bool enabled) async {
    await QuranService.setTajweedEnabled(enabled);
    if (!mounted) return;
    setState(_syncFromService);
  }

  Future<void> _toggleTajweed() async {
    await _setTajweedEnabled(!_tajweedEnabled);
    if (!mounted) return;
    _scheduleAutoHide();
  }

  Future<void> _showTajweedGuide() async {
    _autoHideTimer?.cancel();
    _setChromeVisible(true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _TajweedGuideSheet(),
    );
    if (!mounted || !_isChromeVisible) return;
    _scheduleAutoHide();
  }

  Future<void> _showManageSheet() async {
    _autoHideTimer?.cancel();
    _setChromeVisible(true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return QuranLibrarySheet(
          currentPage: _currentPage,
          onSelectPage: _jumpToPage,
          selectedFontId: _selectedFontId,
          selectedReciterId: _selectedReciterId,
          onChangeFont: _changeFont,
          onChangeReciter: _changeReciter,
          tajweedEnabled: _tajweedEnabled,
          onChangeTajweed: _setTajweedEnabled,
        );
      },
    );
    if (!mounted) return;
    setState(_syncFromService);
  }

  Future<void> _showUnderstandingSheet() async {
    final ayahs = QuranService.getDisplayAyahsForPage(
      _currentPage,
      focusSurahNumber: _focusSurahNumber,
    );
    if (ayahs.isEmpty) return;

    _autoHideTimer?.cancel();
    _setChromeVisible(true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return QuranUnderstandingSheet(
          pageNumber: _currentPage,
          ayahs: ayahs,
          arabicFontFamily: QuranService.selectedFontOption.fontFamily,
        );
      },
    );
    if (!mounted || !_isChromeVisible) return;
    _scheduleAutoHide();
  }

  Future<void> _markCurrentPageRead({bool postPrayer = false}) async {
    final nextPage = await QuranService.markPageRead(_currentPage);
    if (!mounted) return;

    if (postPrayer) {
      setState(() => _postPrayerPageCompleted = true);
    }

    if (nextPage != _currentPage) {
      await _pageController.animateToPage(
        nextPage - 1,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Saved. Continue from page $nextPage.'),
      ),
    );
  }

  Future<void> _completePostPrayerPage() async {
    await _markCurrentPageRead(postPrayer: true);
  }

  @override
  Widget build(BuildContext context) {
    if (QuranService.quranData == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final mediaPadding = MediaQuery.paddingOf(context);
    final pageSurahs = QuranService.getSurahsForPage(
      _currentPage,
      focusSurahNumber: _focusSurahNumber,
    );
    final primarySurah = pageSurahs.isEmpty ? null : pageSurahs.first;
    final currentJuz = QuranService.getJuzForPage(
          _currentPage,
          focusSurahNumber: _focusSurahNumber,
        ) ??
        1;
    final isBookmarked = QuranService.isBookmarked(_currentPage);
    final isPlayingCurrentSurah =
        _isAudioPlaying && _playingSurah == primarySurah?.number;
    final hasAudioOverlay = _playingSurah != null || _audioBusy;
    final readerControlsInset =
        widget.postPrayerPrayerName != null && !_postPrayerPageCompleted
            ? 214.0
            : 148.0;
    final horizontalInset =
        _isChromeVisible ? _visibleHorizontalInset : _immersiveHorizontalInset;
    final topInset = mediaPadding.top + (_isChromeVisible ? 56 : 2);
    final bottomInset = mediaPadding.bottom +
        (hasAudioOverlay
            ? (_isChromeVisible ? 94 : 68)
            : (_isChromeVisible ? readerControlsInset : 6));

    return Scaffold(
      backgroundColor: const Color(0xFFF2EADB),
      body: Stack(
        children: [
          Positioned.fill(child: _buildBackdrop()),
          Positioned.fill(
            child: AnimatedPadding(
              duration: _chromeDuration,
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.fromLTRB(
                horizontalInset,
                topInset,
                horizontalInset,
                bottomInset,
              ),
              child: PageView.builder(
                controller: _pageController,
                itemCount: QuranService.getTotalPages(),
                physics: const BouncingScrollPhysics(),
                onPageChanged: _handlePageChanged,
                itemBuilder: (context, index) {
                  return AnimatedPadding(
                    duration: _chromeDuration,
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.zero,
                    child: QuranPageViewer(
                      pageNumber: index + 1,
                      arabicFontFamily:
                          QuranService.selectedFontOption.fontFamily,
                      immersive: !_isChromeVisible,
                      showTajweed: _tajweedEnabled,
                      focusSurahNumber: _focusSurahNumber,
                      onToggleChrome: _toggleChrome,
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            top: mediaPadding.top + 8,
            child: _buildOverlayChrome(
              visible: _isChromeVisible,
              hiddenOffset: const Offset(0, -0.12),
              child: _buildTopBar(
                context,
                surahs: pageSurahs,
                currentJuz: currentJuz,
                isBookmarked: isBookmarked,
                isPlayingCurrentSurah: isPlayingCurrentSurah,
                primarySurah: primarySurah,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: mediaPadding.top + 18,
            child: IgnorePointer(
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                offset: _showPageFlash ? Offset.zero : const Offset(0, -0.08),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  opacity: _showPageFlash ? 1 : 0,
                  child: Center(
                    child: _PageContextBadge(
                      page: _currentPage,
                      juz: currentJuz,
                      surahLabel: primarySurah?.englishName ??
                          QuranService.getSurahNamesForPage(
                            _currentPage,
                            focusSurahNumber: _focusSurahNumber,
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: mediaPadding.bottom + 10,
            child: _buildBottomOverlay(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBackdrop() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFF8F3EA),
            Color(0xFFF2EBDE),
            Color(0xFFECE4D6),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            left: -20,
            child: _BackdropGlow(
              size: 220,
              color: AppColors.emerald.withValues(alpha: 0.08),
            ),
          ),
          Positioned(
            right: -60,
            bottom: 120,
            child: _BackdropGlow(
              size: 240,
              color: AppColors.gold.withValues(alpha: 0.08),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayChrome({
    required bool visible,
    required Offset hiddenOffset,
    required Widget child,
  }) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: _chromeDuration,
        curve: Curves.easeOutCubic,
        offset: visible ? Offset.zero : hiddenOffset,
        child: AnimatedOpacity(
          duration: _chromeDuration,
          curve: Curves.easeOutCubic,
          opacity: visible ? 1 : 0,
          child: child,
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context, {
    required List<Surah> surahs,
    required int currentJuz,
    required bool isBookmarked,
    required bool isPlayingCurrentSurah,
    required Surah? primarySurah,
  }) {
    final canPop = Navigator.of(context).canPop();
    final exitReader =
        canPop ? () => Navigator.of(context).maybePop() : widget.onExitReader;
    final surahLabel = surahs.isEmpty
        ? 'Quran'
        : surahs.map((surah) => surah.englishName).join(' • ');

    return _ReaderChromeSurface(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          _ReaderIconButton(
            buttonKey: const ValueKey<String>('quran-reader-back'),
            icon: Icons.arrow_back_rounded,
            onPressed: exitReader,
            tooltip: 'Back',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Page $_currentPage • Juz $currentJuz',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: AppColors.ink,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  surahLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        color: AppColors.slate,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _ReaderIconButton(
            icon: isBookmarked
                ? Icons.bookmark_rounded
                : Icons.bookmark_border_rounded,
            onPressed: _toggleBookmark,
            tooltip: isBookmarked ? 'Remove bookmark' : 'Bookmark page',
            emphasized: isBookmarked,
          ),
          const SizedBox(width: 8),
          _ReaderIconButton(
            icon: _audioBusy
                ? Icons.sync_rounded
                : isPlayingCurrentSurah
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
            onPressed: primarySurah == null || _audioBusy ? null : _toggleAudio,
            tooltip:
                isPlayingCurrentSurah ? 'Pause recitation' : 'Play recitation',
            emphasized: isPlayingCurrentSurah,
          ),
          const SizedBox(width: 8),
          _ReaderIconButton(
            icon: Icons.translate_rounded,
            onPressed: _showUnderstandingSheet,
            tooltip: 'Translation and tafsir',
          ),
          const SizedBox(width: 8),
          _ReaderIconButton(
            icon: Icons.more_horiz_rounded,
            onPressed: _showManageSheet,
            tooltip: 'Manage',
          ),
        ],
      ),
    );
  }

  Widget _buildBottomOverlay(BuildContext context) {
    final hasAudioOverlay = _playingSurah != null || _audioBusy;

    if (hasAudioOverlay) {
      return AnimatedSwitcher(
        duration: _chromeDuration,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.12),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: _isChromeVisible
            ? _buildMiniPlayer(context, compact: false)
            : _buildMiniPlayer(context, compact: true),
      );
    }

    return _buildOverlayChrome(
      visible: _isChromeVisible,
      hiddenOffset: const Offset(0, 0.12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.postPrayerPrayerName != null &&
              !_postPrayerPageCompleted) ...[
            _buildPostPrayerCompletion(context),
            const SizedBox(height: 8),
          ],
          _buildReadingTools(context),
          const SizedBox(height: 8),
          _buildPageNavigator(context),
        ],
      ),
    );
  }

  Widget _buildReadingTools(BuildContext context) {
    final showInlineMarkRead = widget.initialSurah == null &&
        (widget.postPrayerPrayerName == null || _postPrayerPageCompleted);

    return _ReaderChromeSurface(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: Row(
        children: [
          if (showInlineMarkRead) ...[
            Expanded(
              child: _ReaderToolButton(
                icon: Icons.check_circle_rounded,
                label: 'Mark read',
                onPressed: () => _markCurrentPageRead(),
                tooltip: 'Save this Quran page as read today',
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: _ReaderToolButton(
              icon: Icons.translate_rounded,
              label: 'Meaning',
              onPressed: _showUnderstandingSheet,
              tooltip: 'Translation and tafsir',
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ReaderToolButton(
              icon: Icons.palette_rounded,
              label: _tajweedEnabled ? 'Tajweed on' : 'Tajweed off',
              onPressed: _toggleTajweed,
              selected: _tajweedEnabled,
              tooltip: _tajweedEnabled
                  ? 'Hide tajweed colors'
                  : 'Show tajweed colors',
            ),
          ),
          const SizedBox(width: 8),
          _ReaderIconButton(
            icon: Icons.info_outline_rounded,
            onPressed: _showTajweedGuide,
            tooltip: 'Tajweed colors',
          ),
        ],
      ),
    );
  }

  Widget _buildPostPrayerCompletion(BuildContext context) {
    final prayerName = widget.postPrayerPrayerName ?? 'prayer';
    return _ReaderChromeSurface(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.emerald.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.auto_stories_rounded,
              size: 19,
              color: AppColors.emerald,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Quran after $prayerName - page $_currentPage',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            key: const ValueKey<String>('post-prayer-complete-page'),
            onPressed: _completePostPrayerPage,
            icon: const Icon(Icons.check_rounded, size: 18),
            label: const Text('Mark read'),
          ),
        ],
      ),
    );
  }

  Widget _buildPageNavigator(BuildContext context) {
    final totalPages = QuranService.getTotalPages();
    final displayedPage = (_scrubbingPageValue ?? _currentPage.toDouble())
        .round()
        .clamp(1, totalPages);
    final pageSurah = QuranService.getSurahNamesForPage(
      displayedPage,
      focusSurahNumber: _focusSurahNumber,
    );

    return _ReaderChromeSurface(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          _ReaderIconButton(
            icon: Icons.chevron_left_rounded,
            onPressed:
                _currentPage > 1 ? () => _jumpToPage(_currentPage - 1) : null,
            tooltip: 'Previous page',
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: _showManageSheet,
                    child: Column(
                      children: [
                        Text(
                          'Page $displayedPage of $totalPages',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          pageSurah,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.slate,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 3,
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 12),
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      activeTrackColor: AppColors.emerald,
                      inactiveTrackColor: const Color(0xFFE1D7C8),
                      thumbColor: AppColors.emerald,
                    ),
                    child: Slider(
                      value: displayedPage.toDouble(),
                      min: 1,
                      max: totalPages.toDouble(),
                      divisions: totalPages - 1,
                      label: 'Page $displayedPage',
                      onChanged: (value) {
                        setState(() => _scrubbingPageValue = value);
                      },
                      onChangeEnd: (value) async {
                        final targetPage = value.round().clamp(1, totalPages);
                        setState(() => _scrubbingPageValue = null);
                        await _jumpToPage(targetPage);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          _ReaderIconButton(
            icon: Icons.chevron_right_rounded,
            onPressed: _currentPage < QuranService.getTotalPages()
                ? () => _jumpToPage(_currentPage + 1)
                : null,
            tooltip: 'Next page',
          ),
        ],
      ),
    );
  }

  Widget _buildMiniPlayer(BuildContext context, {required bool compact}) {
    final surahNumber = _playingSurah;
    final surahName = surahNumber == null
        ? 'Recitation'
        : QuranService.getSurahName(surahNumber);
    final durationMs = _audioDuration.inMilliseconds.toDouble();
    final positionMs = _audioPosition.inMilliseconds.toDouble();
    final sliderMax = durationMs <= 0 ? 1.0 : durationMs;
    final sliderValue = positionMs.clamp(0.0, sliderMax);

    if (compact) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: GestureDetector(
          onTap: () => _setChromeVisible(true),
          child: _ReaderChromeSurface(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.ink.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.graphic_eq_rounded,
                    size: 18,
                    color: AppColors.emerald,
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    surahName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(width: 10),
                _ReaderIconButton(
                  icon: _isAudioPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  onPressed: surahNumber == null || _audioBusy
                      ? null
                      : () => QuranService.playSurahAudio(surahNumber),
                  tooltip: 'Toggle audio',
                  emphasized: _isAudioPlaying,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return _ReaderChromeSurface(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.ink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.graphic_eq_rounded,
                  color: AppColors.emerald,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surahName,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      QuranService.selectedReciterOption.name,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.slate,
                          ),
                    ),
                  ],
                ),
              ),
              _ReaderIconButton(
                icon: _isAudioPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                onPressed: surahNumber == null || _audioBusy
                    ? null
                    : () => QuranService.playSurahAudio(surahNumber),
                tooltip: 'Toggle audio',
                emphasized: _isAudioPlaying,
              ),
              const SizedBox(width: 8),
              _ReaderIconButton(
                icon: Icons.stop_rounded,
                onPressed: _audioBusy ? null : _stopAudio,
                tooltip: 'Stop audio',
              ),
            ],
          ),
          const SizedBox(height: 10),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: sliderValue,
              min: 0,
              max: sliderMax,
              onChanged:
                  surahNumber == null || durationMs <= 0 ? null : _seekAudio,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _formatDuration(_audioPosition),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.slate,
                    ),
              ),
              Text(
                _formatDuration(_audioDuration),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.slate,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}

class _ReaderChromeSurface extends StatelessWidget {
  const _ReaderChromeSurface({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: AppColors.white.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFE7DCCA).withValues(alpha: 0.74),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _PageContextBadge extends StatelessWidget {
  const _PageContextBadge({
    required this.page,
    required this.juz,
    required this.surahLabel,
  });

  final int page;
  final int juz;
  final String surahLabel;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0xFFE7DCCA).withValues(alpha: 0.82),
            ),
          ),
          child: Text(
            '$surahLabel • Page $page • Juz $juz',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
      ),
    );
  }
}

class _ReaderIconButton extends StatelessWidget {
  const _ReaderIconButton({
    this.buttonKey,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.emphasized = false,
  });

  final Key? buttonKey;
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final activeColor = emphasized ? AppColors.emerald : AppColors.ink;
    final bgColor = emphasized
        ? AppColors.emerald.withValues(alpha: 0.14)
        : AppColors.ink.withValues(alpha: 0.06);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: buttonKey,
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              icon,
              size: 20,
              color: onPressed == null
                  ? AppColors.slate.withValues(alpha: 0.42)
                  : activeColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderToolButton extends StatelessWidget {
  const _ReaderToolButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.tooltip,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String tooltip;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.emerald : AppColors.ink;
    final background = selected
        ? AppColors.emerald.withValues(alpha: 0.14)
        : AppColors.ink.withValues(alpha: 0.055);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: foreground),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: foreground,
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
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

class _TajweedGuideSheet extends StatelessWidget {
  const _TajweedGuideSheet();

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Container(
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD8CCB8),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.emerald.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.palette_rounded,
                          color: AppColors.emerald,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Tajweed colors',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: QuranTajweedStyles.legend
                        .map((entry) => _TajweedLegendChip(entry: entry))
                        .toList(growable: false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TajweedLegendChip extends StatelessWidget {
  const _TajweedLegendChip({required this.entry});

  final QuranTajweedLegendEntry entry;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 148, maxWidth: 220),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F0E3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE7DCCA)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: entry.color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.slate,
                          fontSize: 11.5,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackdropGlow extends StatelessWidget {
  const _BackdropGlow({
    required this.size,
    required this.color,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          boxShadow: [
            BoxShadow(
              color: color,
              blurRadius: 80,
              spreadRadius: 16,
            ),
          ],
        ),
      ),
    );
  }
}
