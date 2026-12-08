// ignore_for_file: unused_field, depend_on_referenced_packages, use_build_context_synchronously, deprecated_member_use

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:islamic_app/services/quran_services.dart';
import 'package:islamic_app/services/surahs_list_services.dart';
import 'package:islamic_app/data/mushaf_page_map.dart';
import 'package:islamic_app/widgets/app_them.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:islamic_app/models/verse.dart';
import 'package:islamic_app/models/surah.dart';
import 'package:islamic_app/globals.dart';
import 'package:islamic_app/screens/surah_audio_player_page.dart';
import 'package:islamic_app/screens/tajweed_marks_page.dart';
import 'package:islamic_app/screens/tafsir_page.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/gestures.dart';
import 'package:dio/dio.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:islamic_app/services/memorization_service.dart';
import 'package:permission_handler/permission_handler.dart';

class SurahDetailPage extends StatefulWidget {
  final int surahId;
  final String surahName;
  final String arabicName;
  final int? targetVerseNumber; // New parameter for scrolling to specific verse
  final String?
      openSource; // New parameter: 'daily_ayah', 'surah_list', 'other'
  final bool startAtLastPage;

  const SurahDetailPage(
    this.surahName,
    this.surahId,
    this.arabicName, {
    super.key,
    this.targetVerseNumber,
    this.openSource,
    this.startAtLastPage = false,
  });

  @override
  State<SurahDetailPage> createState() => _SurahDetailPageState();
}

class _SurahDetailPageState extends State<SurahDetailPage>
    with WidgetsBindingObserver {
  final Color _primaryColor = const Color(0xFF8B0000);
  final Color _textColor = const Color(0xFF333333);
  final Color _cardColor = Colors.white;
  PageController _pageController = PageController();
  final Map<int, ScrollController> _pageScrollControllers = {};
  final AudioPlayer _audioPlayer = AudioPlayer();
  final TextEditingController _searchController = TextEditingController();
  bool _isFirstTimeOpen = true;

  String? _selectedReaderKey;

  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  static const int _mediaNotificationId = 999999;

  final List<String> _khatmaDuaPages = [
    // Page 1
    'اللَّهُمَّ ارْحَمْنِي بِالقُرْآنِ وَاجْعَلْهُ لِي إِمَامًا وَنُورًا وَهُدًى وَرَحْمَةً *\n\nاللَّهُمَّ ذَكِّرْنِي مِنْهُ مَا نَسِيتُ وَعَلِّمْنِي مِنْهُ مَا جَهِلْتُ وَارْزُقْنِي تِلَاوَتَهُ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ وَاجْعَلْهُ لِي حُجَّةً يَا رَبَّ العَالَمِينَ *\n\nاللَّهُمَّ اجْعَلِ القُرْآنَ رَبِيعَ قُلُوبِنَا وَنُورَ صُدُورِنَا وَجَلَاءَ أَحْزَانِنَا وَذَهَابَ هُمُومِنَا وَغُمُومِنَا *',

    // Page 2
    'اللَّهُمَّ أَصْلِحْ لِي دِينِي الَّذِي هُوَ عِصْمَةُ أَمْرِي، وَأَصْلِحْ لِي دُنْيَايَ الَّتِي فِيهَا مَعَاشِي، وَأَصْلِحْ لِي آخِرَتِي الَّتِي فِيهَا مَعَادِي، وَاجْعَلِ الحَيَاةَ زِيَادَةً لِي فِي كُلِّ خَيْرٍ، وَاجْعَلِ المَوْتَ رَاحَةً لِي مِنْ كُلِّ شَرٍّ *\n\nاللَّهُمَّ اجْعَلْ خَيْرَ عُمْرِي آخِرَهُ وَخَيْرَ عَمَلِي خَوَاتِمَهُ وَخَيْرَ أَيَّامِي يَوْمَ أَلْقَاكَ فِيهِ *',

    // Page 3
    'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِيشَةً هَنِيَّةً وَمِيتَةً سَوِيَّةً وَمَرَدًّا غَيْرَ مُخْزٍ وَلاَ فَاضِحٍ *\n\nاللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ المَسْأَلَةِ وَخَيْرَ الدُّعَاءِ وَخَيْرَ النَّجَاحِ وَخَيْرَ العِلْمِ وَخَيْرَ العَمَلِ وَخَيْرَ الثَّوَابِ وَخَيْرَ الحَيَاةِ وَخَيْرَ المَمَاتِ *',

    // Page 4
    'وَثَبِّتْنِي وَثَقِّلْ مَوَازِينِي وَحَقِّقْ إِيمَانِي وَارْفَعْ دَرَجَتِي وَتَقَبَّلْ صَلَاتِي وَصِيَامِي وَصَدَقَتِي وَاغْفِرْ ذَنْبِي وَاسْتُرْ عَوْرَتِي *\n\nاللَّهُمَّ اغْفِرْ لِي وَلِوَالِدَيَّ وَلِلْمُؤْمِنِينَ وَالمُؤْمِنَاتِ الأَحْيَاءِ مِنْهُمْ وَالأَمْوَاتِ *',

    // Page 5
    'اللَّهُمَّ إِنِّي أَسْأَلُكَ الفَوْزَ يَوْمَ القَضَاءِ وَالنَّجَاةَ يَوْمَ التَّلَاقِي وَالرِّضْوَانَ يَوْمَ العَرْضِ عَلَيْكَ وَالفَوْزَ بِالجَنَّةِ وَالنَّجَاةَ مِنَ النَّارِ *\n\nاللَّهُمَّ إِنِّي أَسْأَلُكَ خَيْرَ مَا فِي الدُّنْيَا وَالآخِرَةِ وَخَيْرَ عَاقِبَةِ الأَمْرِ كُلِّهِ *',

    // Page 6
    'اللَّهُمَّ إِنِّي أَسْأَلُكَ العَفْوَ وَالعَافِيَةَ فِي الدُّنْيَا وَالآخِرَةِ *\n\nاللَّهُمَّ عَافِنِي فِي بَدَنِي وَبَصِّرْنِي فِي دِينِي وَبَارِكْ لِي فِي رِزْقِي وَاغْفِرْ لِي ذَنْبِي *',

    // Page 7
    'اللَّهُمَّ اجْعَلِ القُرْآنَ لَنَا فِي الدُّنْيَا قَرِينًا، وَفِي القَبْرِ مُؤْنِسًا، وَفِي القِيَامَةِ شَفِيعًا، وَعَلَى الصِّرَاطِ نُورًا، وَإِلَى الجَنَّةِ رَفِيقًا، وَمِنَ النَّارِ سِتْرًا وَحِجَابًا *',

    // Page 8
    'اللَّهُمَّ اجْعَلْنَا مِنْ أَهْلِ القُرْآنِ الَّذِينَ هُمْ أَهْلُكَ وَخَاصَّتُكَ *\n\nاللَّهُمَّ ارْزُقْنَا حُسْنَ تِلَاوَتِهِ وَالعَمَلَ بِهِ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ *',

    // Page 9
    'اللَّهُمَّ اغْفِرْ لَنَا ذُنُوبَنَا كُلَّهَا دِقَّهَا وَجِلَّهَا، أَوَّلَهَا وَآخِرَهَا، عَلَانِيَتَهَا وَسِرَّهَا *\n\nاللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ العَفْوَ فَاعْفُ عَنَّا *',

    // Page 10 (Final)
    'اللَّهُمَّ لاَ تَجْعَلِ القُرْآنَ حُجَّةً عَلَيْنَا وَاجْعَلْهُ حُجَّةً لَنَا *\n\nرَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيعُ العَلِيمُ وَتُبْ عَلَيْنَا إِنَّكَ أَنْتَ التَّوَّابُ الرَّحِيمُ *\n\nسُبْحَانَ رَبِّكَ رَبِّ العِزَّةِ عَمَّا يَصِفُونَ وَسَلَامٌ عَلَى المُرْسَلِينَ وَالحَمْدُ لِلَّهِ رَبِّ العَالَمِينَ *'
  ];

  List<Verse>? verses;
  List<Verse>? filteredVerses;
  String? _allVersesText;
  int? _lastClickedVerse;
  bool isLoading = true;
  String errorMessage = '';
  PlayerState _playerState = PlayerState.stopped;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _isPlaying = false;
  bool _showAudioControls = false;
  bool _isDownloaded = false;
  bool _isDownloading = false;
  bool _isPlayButtonLoading = false;
  double _downloadProgress = 0.0;
  String? _localAudioPath;
  double _fontSize = 24.0;
  int? _selectedVerse;
  bool _isSearching = false;
  String _searchQuery = '';

  bool _isFabMenuOpen = false;
  bool _isJuzDialogVisible = false;
  String? _currentJuzNumber;
  bool _showScrollInstruction = false;
  CancelToken? _downloadCancelToken;

  // Memorization state
  bool _isMemorizationMode = false;
  bool _isRecording = false;
  bool _isVerifying = false; // جاري التحقق
  String? _recognizedText;
  double _similarityScore = 0.0;
  bool _showMemorizationResult = false;
  bool _isMemorizationInitialized = false;
  int _currentMemorizationVerseIndex = 0;
  int _memorizationStartIndex = 0; // Track where memorization started
  int? _lastMemorizationVerseIndex; // Next verse index to recite (resume point)
  int? _lastRecitedVerseIndex; // Last verse index successfully recited
  bool _showVerseForReview = false;
  bool _showErrorIndicator = false;
  Timer? _silenceTimer;
  Timer? _resultDisplayTimer;
  Timer? _restartDebounceTimer;
  Timer? _waveformTimer; // For simulated audio waveform on Android
  Timer? _fadeTimer; // For verse text fade in/out animation
  DateTime? _memorizationHideStartTime; // When verses started hiding
  final Map<int, DateTime> _verseRevealStartTimes =
      <int, DateTime>{}; // Per-verse fade-in start times
  static const Duration _memorizationFadeDuration = Duration(milliseconds: 600);
  DateTime? _lastSnackbarTime; // Track last snackbar shown to avoid spamming
  static const Duration _snackbarDebounceDuration =
      Duration(seconds: 10); // Show snackbar at most every 10 seconds
  bool _isRestarting = false;
  final Set<int> _memorizedVerseIndices = <int>{};
  final Set<int> _incorrectVerseIndices = <int>{};
  int? _lastIncorrectVerseNumber;
  int _processedSpokenWordCount = 0;
  int _guidedBaselineWordCount = 0; // word cursor for current verse attempt
  String?
      _guidedBaselineText; // recognized text consumed so far (reset detection)
  List<List<String>> _normalizedSurahVerseWords = const [];
  bool _isCompletingMemorization = false;
  bool _isProcessingContinuousResult = false;
  Timer? _errorBannerTimer;
  double _soundLevel = 0.0; // For audio visualization
  List<double> _soundHistory = []; // History for waveform

  // Quran Teacher mode (مصحف المعلم)
  final AudioPlayer _teacherAudioPlayer = AudioPlayer();
  bool _isTeacherMode = false;
  int _teacherVerseIndex = 0;
  String? _teacherReaderKey;
  bool _teacherListening = false; // Mic open for user recitation
  bool _teacherAwaitingAudio = false; // Teacher audio is playing
  bool _teacherEvaluating = false; // Verifying the user's recitation
  String _teacherHeardText = '';
  String? _teacherFeedback; // 'correct' | 'wrong' result shown in banner
  Timer? _teacherResultTimer;
  bool _teacherVerseHidden = false; // current verse text hidden on user's turn
  DateTime? _teacherVerseAnimStart; // fade start for teacher verse hide/reveal
  Timer? _teacherSilenceTimer;
  Timer? _teacherRetryTimer;

  // Teacher progress tracking
  int? _teacherLastVerseIndex; // Next verse index to recite (resume point)
  int? _teacherLastRecitedIndex; // Last verse index successfully recited

  // Auto-scroll state
  bool _isAutoScrolling = false;
  bool _wasAutoScrollingBeforeTouch = false;
  Timer? _autoScrollTimer;
  double _autoScrollSpeed = 0.7;
  bool _isWaitingAtStart = false;
  bool _isWaitingAtEnd = false;
  DateTime? _waitStartTime;
  int _waitAtStartMs = 1000;
  int _waitAtEndMs = 1000;

  static const String _autoScrollSpeedKey = 'auto_scroll_speed';
  static const String _autoScrollWaitStartMsKey = 'auto_scroll_wait_start_ms';
  static const String _autoScrollWaitEndMsKey = 'auto_scroll_wait_end_ms';
  static const String _autoScrollFirstTimeKey = 'auto_scroll_first_time';
  static const String _memorizationInfoShownKey = 'memorization_info_shown';
  static const String _teacherInfoShownKey = 'teacher_info_shown';
  static const String _teacherLastVerseKey = 'teacher_last_verse';
  static const String _teacherLastRecitedKey = 'teacher_last_recited';

  final int _pageSize = 10;
  int _currentPage = 0;
  int _savedLastPage = 0;
  double _pendingRestoreOffset = 0.0;

  List<List<Verse>> _mushafPages = const [];
  List<int> _mushafPageNumbers = const [];

  // Flag to determine if we should save position
  bool _shouldSavePosition = false;

  // Flag to track if current session should allow saving (prevents daily ayah from affecting saved positions)
  bool _allowPositionSaving = false;

  bool _isKhatmaSession = false;

  // Adjacent surah navigation
  List<Chapter>? _allChapters;
  Chapter? _previousSurah;
  Chapter? _nextSurah;
  bool _isNavigatingToAdjacentSurah = false;

  bool get _canSwipeToPreviousSurah =>
      _previousSurah != null && _searchQuery.isEmpty && !_isMemorizationMode;

  bool get _canSwipeToNextSurah =>
      _nextSurah != null && _searchQuery.isEmpty && !_isMemorizationMode;

  int get _prevPageOffset => _canSwipeToPreviousSurah ? 1 : 0;

  int _pageViewIndexForRealPage(int realPage) => _prevPageOffset + realPage;

  void _syncPageControllerToCurrentPage() {
    if (!mounted || !_pageController.hasClients) return;
    final target = _pageViewIndexForRealPage(_currentPage);
    if (_pageController.page?.round() != target) {
      _pageController.jumpToPage(target);
    }
  }

  ScrollController _scrollControllerForPage(int page) {
    return _pageScrollControllers.putIfAbsent(page, () => ScrollController());
  }

  Future<void> _loadAllChapters() async {
    try {
      final chaptersData = await SurahsListServices.loadLocalChapters();
      if (mounted) {
        setState(() {
          _allChapters = chaptersData.chapters;
          _findAdjacentSurahs();
        });
      }
    } catch (e) {
      print('Error loading chapters: $e');
    }
  }

  void _findAdjacentSurahs() {
    if (_allChapters == null || _allChapters!.isEmpty) return;

    final currentIndex =
        _allChapters!.indexWhere((c) => c.id == widget.surahId);
    setState(() {
      _previousSurah =
          currentIndex > 0 ? _allChapters![currentIndex - 1] : null;
      _nextSurah =
          (currentIndex >= 0 && currentIndex < _allChapters!.length - 1)
              ? _allChapters![currentIndex + 1]
              : null;
    });
  }

  void _navigateToSurah(Chapter targetSurah, {bool startAtLastPage = false}) {
    if (!mounted || _isDisposed) return;

    // Close FAB menu before navigating
    setState(() {
      _isFabMenuOpen = false;
    });

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 180),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (context, animation, secondaryAnimation) =>
            SurahDetailPage(
          targetSurah.nameSimple,
          targetSurah.id,
          targetSurah.nameArabic,
          openSource: widget.openSource,
          startAtLastPage: startAtLastPage,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: Curves.easeOut,
            ),
            child: child,
          );
        },
      ),
    );
  }

  Widget _buildSurahTransitionBookPage(Chapter surah, {required bool isNext}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: primaryColor.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      color: _primaryColor,
                      size: 36,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'سورة ${surah.nameArabic}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: arabicFontFamily,
                        fontSize: (_fontSize + 8).clamp(24.0, 40.0),
                        fontWeight: FontWeight.bold,
                        color: _primaryColor,
                        height: 1.6,
                      ),
                    ),
                    if (isEnglish) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Surah ${surah.nameSimple}',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.getFont(
                          fontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _textColor.withOpacity(0.8),
                        ),
                      ),
                    ],
                    if (isNext && surah.id != 9 && surah.id != 1) ...[
                      const SizedBox(height: 16),
                      Text(
                        'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: arabicFontFamily,
                          fontSize: (_fontSize + 2).clamp(20.0, 34.0),
                          fontWeight: FontWeight.bold,
                          color: _primaryColor,
                          height: 1.8,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      isNext
                          ? (isEnglish
                              ? 'Opening next Surah...'
                              : 'جاري فتح السورة التالية...')
                          : (isEnglish
                              ? 'Opening previous Surah...'
                              : 'جاري فتح السورة السابقة...'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.getFont(
                        fontFamily,
                        fontSize: 13,
                        color: _textColor.withOpacity(0.65),
                      ),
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

  Future<void> _buildMushafPages() async {
    final localVerses = verses;
    if (localVerses == null || localVerses.isEmpty) return;

    final chapters = await SurahsListServices.loadLocalChapters();
    final chapter = chapters.chapters.firstWhere(
      (c) => c.id == widget.surahId,
    );

    if (chapter.pages.length < 2) return;

    final startPage = chapter.pages[0];
    final endPage = chapter.pages[1];

    final mushafPages = <List<Verse>>[];
    final mushafPageNumbers = <int>[];

    for (int page = startPage; page <= endPage; page++) {
      if (page <= 0 || page >= mushafPageStarts.length) continue;

      final start = mushafPageStarts[page];
      final next = (page + 1 < mushafPageStarts.length)
          ? mushafPageStarts[page + 1]
          : const <int>[];

      if (start.length < 2) continue;

      int startAyah;
      if (start[0] == widget.surahId) {
        startAyah = start[1];
      } else {
        startAyah = 1;
      }

      int endAyah;
      if (next.length >= 2 && next[0] == widget.surahId) {
        endAyah = next[1] - 1;
      } else {
        endAyah = localVerses.length;
      }

      if (startAyah < 1) startAyah = 1;
      if (endAyah > localVerses.length) endAyah = localVerses.length;
      if (startAyah > endAyah) continue;

      final pageVerses =
          localVerses.sublist(startAyah - 1, endAyah); // end is exclusive
      mushafPages.add(pageVerses);
      mushafPageNumbers.add(page);
    }

    if (!mounted) return;
    setState(() {
      _mushafPages = mushafPages;
      _mushafPageNumbers = mushafPageNumbers;
      _currentPage = _currentPage.clamp(0, _maxPageIndexForCurrentList());
    });
  }

  void _goToFirstPage() {
    setState(() {
      _currentPage = 0;
      _pendingRestoreOffset = 0.0;
      _isFabMenuOpen = false;
      _isSearching = false;
    });

    _searchController.clear();
    _searchQuery = '';
    _filterVerses();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_pageViewIndexForRealPage(0));
      }
      final controller = _scrollControllerForPage(0);
      if (controller.hasClients) {
        controller.jumpTo(0.0);
      }
    });
  }

  // Auto-scroll methods
  void _startAutoScroll() {
    if (_isAutoScrolling) return;

    setState(() {
      _isAutoScrolling = true;
      _isWaitingAtStart = true;
      _waitStartTime = DateTime.now();
    });

    // Keep screen on during auto-scroll
    WakelockPlus.enable();

    _autoScrollTimer =
        Timer.periodic(const Duration(milliseconds: 50), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final controller = _pageScrollControllers[_currentPage];
      if (controller == null || !controller.hasClients) return;

      final maxScroll = controller.position.maxScrollExtent;
      final currentOffset = controller.offset;

      // Check if we're at the start and need to wait
      if (_isWaitingAtStart) {
        final elapsed =
            DateTime.now().difference(_waitStartTime!).inMilliseconds;
        if (elapsed >= _waitAtStartMs) {
          setState(() {
            _isWaitingAtStart = false;
          });
        }
        return;
      }

      // Check if we're at the end and need to wait
      if (_isWaitingAtEnd) {
        final elapsed =
            DateTime.now().difference(_waitStartTime!).inMilliseconds;
        if (elapsed >= _waitAtEndMs) {
          setState(() {
            _isWaitingAtEnd = false;
          });
          // Navigate to next page with animation
          if (_currentPage < _maxPageIndexForCurrentList()) {
            _goToNextPageWithAnimation();
          } else {
            _stopAutoScroll();
          }
        }
        return;
      }

      final newOffset = currentOffset + _autoScrollSpeed;

      if (newOffset >= maxScroll) {
        // Reached bottom of current page, start waiting
        setState(() {
          _isWaitingAtEnd = true;
          _waitStartTime = DateTime.now();
        });
      } else {
        controller.jumpTo(newOffset);
      }
    });
  }

  bool _isDisposed = false;

  void _stopAutoScroll() {
    _autoScrollTimer?.cancel();
    _autoScrollTimer = null;

    // Allow screen to lock again when auto-scroll stops
    WakelockPlus.disable();

    if (mounted && !_isDisposed) {
      setState(() {
        _isAutoScrolling = false;
        _isWaitingAtStart = false;
        _isWaitingAtEnd = false;
        _waitStartTime = null;
      });
    }
  }

  Future<void> _checkFirstTimeAutoScroll() async {
    final prefs = await SharedPreferences.getInstance();
    final hasUsedAutoScroll = prefs.getBool(_autoScrollFirstTimeKey) ?? false;

    if (!hasUsedAutoScroll) {
      await _showAutoScrollInfoDialog();
      await prefs.setBool(_autoScrollFirstTimeKey, true);
    }
  }

  Future<void> _showAutoScrollInfoDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _primaryColor,
                  _primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.swipe_down,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        isEnglish
                            ? 'Auto-Scroll Started!'
                            : 'بدأ التمرير التلقائي!',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.getFont(
                          fontFamily,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 4,
                              offset: const Offset(1, 1),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isEnglish
                            ? 'Long press the auto-scroll button to customize speed and start/end waiting time'
                            : 'اضغط مطولاً على زر التمرير التلقائي لتخصيص السرعة ووقت الانتظار في البداية والنهاية',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.getFont(
                          fontFamily,
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _primaryColor,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 24,
                          ),
                        ),
                        child: Text(
                          isEnglish ? 'Got it' : 'فهمت',
                          style: GoogleFonts.getFont(
                            fontFamily,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _toggleAutoScroll() async {
    if (_isAutoScrolling) {
      _stopAutoScroll();
    } else {
      await _checkFirstTimeAutoScroll();
      _startAutoScroll();
    }
  }

  void _pauseAutoScroll() {
    if (_isAutoScrolling) {
      _wasAutoScrollingBeforeTouch = true;
      _autoScrollTimer?.cancel();
      _autoScrollTimer = null;
    }
  }

  void _resumeAutoScroll() {
    if (_wasAutoScrollingBeforeTouch) {
      _wasAutoScrollingBeforeTouch = false;
      _isAutoScrolling =
          false; // Reset so _startAutoScroll doesn't return early
      _startAutoScroll();
    }
  }

  Future<void> _loadAutoScrollSpeed() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _autoScrollSpeed = prefs.getDouble(_autoScrollSpeedKey) ?? 0.7;
      _waitAtStartMs = prefs.getInt(_autoScrollWaitStartMsKey) ?? 1000;
      _waitAtEndMs = prefs.getInt(_autoScrollWaitEndMsKey) ?? 1000;
    });
  }

  Future<void> _saveAutoScrollSettings({
    required double speed,
    required int waitAtStartMs,
    required int waitAtEndMs,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_autoScrollSpeedKey, speed);
    await prefs.setInt(_autoScrollWaitStartMsKey, waitAtStartMs);
    await prefs.setInt(_autoScrollWaitEndMsKey, waitAtEndMs);
    setState(() {
      _autoScrollSpeed = speed;
      _waitAtStartMs = waitAtStartMs;
      _waitAtEndMs = waitAtEndMs;
    });
  }

  void _showSpeedControlDialog() {
    double tempSpeed = _autoScrollSpeed;
    double tempWaitStartSeconds = (_waitAtStartMs / 1000.0).clamp(0.0, 10.0);
    double tempWaitEndSeconds = (_waitAtEndMs / 1000.0).clamp(0.0, 10.0);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: Colors.transparent,
              child: Container(
                margin: const EdgeInsets.only(top: 30),
                constraints: const BoxConstraints(maxWidth: 400),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _primaryColor,
                      _primaryColor.withOpacity(0.8),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: _primaryColor.withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(
                    color: Colors.white.withOpacity(0.2),
                    width: 1,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: -20,
                      right: -20,
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.1),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -15,
                      left: -15,
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.08),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.speed,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            isEnglish
                                ? 'Auto-Scroll Settings'
                                : 'إعدادات التمرير التلقائي',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.getFont(
                              fontFamily,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 4,
                                  offset: const Offset(1, 1),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            isEnglish
                                ? 'Adjust speed and waiting time'
                                : 'ضبط السرعة ووقت الانتظار',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.9),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isEnglish ? 'Slow' : 'بطيء',
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white.withOpacity(0.8),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  tempSpeed.toStringAsFixed(1),
                                  style: GoogleFonts.getFont(
                                    fontFamily,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                isEnglish ? 'Fast' : 'سريع',
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white.withOpacity(0.8),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Slider(
                            value: tempSpeed,
                            min: 0.3,
                            max: 3.0,
                            divisions: 27,
                            activeColor: Colors.white,
                            inactiveColor: Colors.white.withOpacity(0.3),
                            onChanged: (value) {
                              setDialogState(() {
                                tempSpeed = value;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isEnglish ? 'Start wait' : 'انتظار البداية',
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white.withOpacity(0.8),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${tempWaitStartSeconds.toStringAsFixed(1)}s',
                                  style: GoogleFonts.getFont(
                                    fontFamily,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: tempWaitStartSeconds,
                            min: 0.0,
                            max: 5.0,
                            divisions: 50,
                            activeColor: Colors.white,
                            inactiveColor: Colors.white.withOpacity(0.3),
                            onChanged: (value) {
                              setDialogState(() {
                                tempWaitStartSeconds = value;
                              });
                            },
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isEnglish ? 'End wait' : 'انتظار النهاية',
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white.withOpacity(0.8),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${tempWaitEndSeconds.toStringAsFixed(1)}s',
                                  style: GoogleFonts.getFont(
                                    fontFamily,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: tempWaitEndSeconds,
                            min: 0.0,
                            max: 5.0,
                            divisions: 50,
                            activeColor: Colors.white,
                            inactiveColor: Colors.white.withOpacity(0.3),
                            onChanged: (value) {
                              setDialogState(() {
                                tempWaitEndSeconds = value;
                              });
                            },
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () => Navigator.pop(context),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor:
                                        Colors.white.withOpacity(0.2),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                  child: Text(
                                    isEnglish ? 'Cancel' : 'إلغاء',
                                    style: GoogleFonts.getFont(
                                      fontFamily,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () async {
                                    final waitStartMs =
                                        (tempWaitStartSeconds * 1000).round();
                                    final waitEndMs =
                                        (tempWaitEndSeconds * 1000).round();
                                    await _saveAutoScrollSettings(
                                      speed: tempSpeed,
                                      waitAtStartMs: waitStartMs,
                                      waitAtEndMs: waitEndMs,
                                    );
                                    Navigator.pop(context);
                                    _showPrimarySnackBar(
                                      isEnglish ? 'Saved' : 'تم الحفظ',
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: _primaryColor,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                  ),
                                  child: Text(
                                    isEnglish ? 'Save' : 'حفظ',
                                    style: GoogleFonts.getFont(
                                      fontFamily,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () {
                              setDialogState(() {
                                tempSpeed = 0.7;
                                tempWaitStartSeconds = 1.0;
                                tempWaitEndSeconds = 1.0;
                              });
                            },
                            child: Text(
                              isEnglish
                                  ? 'Restore Default'
                                  : 'استعادة الافتراضي',
                              style: GoogleFonts.getFont(
                                fontFamily,
                                color: Colors.white.withOpacity(0.9),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _goToNextPageWithAnimation() {
    if (_currentPage < _maxPageIndexForCurrentList()) {
      setState(() {
        _currentPage++;
        _isWaitingAtStart = true;
        _waitStartTime = DateTime.now();
      });
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          _pageViewIndexForRealPage(_currentPage),
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeInOut,
        );
      }
      final controller = _scrollControllerForPage(_currentPage);
      if (controller.hasClients) {
        controller.jumpTo(0.0);
      }
    }
  }

  bool get isEnglish => Globals.languageState ?? true;
  String get fontFamily => isEnglish ? 'Roboto' : 'Tajawal';
  String get arabicFontFamily => 'Scheherazade New';

  static const List<Map<String, String>> _audioReaders = [
    {
      'key': 'minsh',
      'ar': 'محمد صديق المنشاوي',
      'en': 'Muhammad Siddiq Al-Minshawi',
      'edition': 'ar.minshawi',
      'bitrate': '128'
    },
    {
      'key': 'afs',
      'ar': 'مشاري العفاسي',
      'en': 'Mishary Al-Afasy',
      'edition': 'ar.alafasy',
      'bitrate': '128'
    },
    {
      'key': 'sds',
      'ar': 'عبدالرحمن السديس',
      'en': 'Abdul Rahman Al-Sudais',
      'edition': 'ar.abdurrahmaansudais',
      'bitrate': '128'
    },
    {
      'key': 'yasser',
      'ar': 'ياسر الدوسري',
      'en': 'Yasser Al-Dosari',
      'edition': 'ar.yasserdosari',
      'bitrate': '128'
    },
    {
      'key': 'basit',
      'ar': 'عبدالباسط عبدالصمد',
      'en': 'Abdul Basit Abdul Samad',
      'edition': 'ar.abdulbasitmurattal',
      'bitrate': '192'
    },
    {
      'key': 'husr',
      'ar': 'محمود خليل الحصري',
      'en': 'Mahmoud Khalil Al-Hosari',
      'edition': 'ar.husary',
      'bitrate': '128'
    },
    {
      'key': 'maher',
      'ar': 'ماهر المعيقلي',
      'en': 'Maher Al Muaiqly',
      'edition': 'ar.maheralmuaiqly',
      'bitrate': '128'
    }
  ];

  String _editionForReader(String readerKey) {
    final reader = _audioReaders.firstWhere(
      (r) => r['key'] == readerKey,
      orElse: () => _audioReaders[1], // Default to Afasy
    );
    return reader['edition'] ?? 'ar.alafasy';
  }

  String _bitrateForReader(String readerKey) {
    final reader = _audioReaders.firstWhere(
      (r) => r['key'] == readerKey,
      orElse: () => _audioReaders[1], // Default to Afasy
    );
    return reader['bitrate'] ?? '128';
  }

  String _serverForReader(String readerKey) {
    switch (readerKey) {
      case 'minsh':
        return 'server10';
      case 'afs':
        return 'server8';
      case 'sds':
      case 'yasser':
        return 'server11';
      case 'basit':
        return 'server7';
      case 'husr':
        return 'server13';
      case 'maher':
        return 'server12';
      default:
        return 'server8';
    }
  }

  String _buildSurahAudioUrl(String readerKey) {
    final server = _serverForReader(readerKey);
    return 'https://$server.mp3quran.net/$readerKey/${widget.surahId.toString().padLeft(3, '0')}.mp3';
  }

  String _audioPrefsKey(String readerKey) =>
      'audio_${widget.surahId}_$readerKey';
  String _readerPrefsKey() => 'audio_reader_${widget.surahId}';
  Future<String> _teacherVerseAudioPath(
      String readerKey, int verseNumber) async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/teacher_verse_audio/$readerKey/${widget.surahId}/$verseNumber.mp3';
  }

  Future<void> _downloadTeacherVerseAudio(
    String readerKey, {
    required void Function(int completed, int total) onProgress,
  }) async {
    final total = verses?.length ?? 0;
    if (total == 0) {
      throw StateError('Cannot download verse audio before verses are loaded');
    }

    final firstGlobalVerseNumber =
        await _getGlobalVerseNumber(widget.surahId, 1);
    final pendingVerses = <int>[];
    for (var verseNumber = 1; verseNumber <= total; verseNumber++) {
      final path = await _teacherVerseAudioPath(readerKey, verseNumber);
      final file = File(path);
      if (await file.exists() && await file.length() > 0) {
        continue;
      }
      pendingVerses.add(verseNumber);
    }

    var completed = total - pendingVerses.length;
    onProgress(completed, total);
    var nextIndex = 0;
    Object? firstError;
    StackTrace? firstStackTrace;
    final dio = Dio();

    Future<void> worker() async {
      while (firstError == null && nextIndex < pendingVerses.length) {
        if (_downloadCancelToken?.isCancelled ?? false) return;
        final verseNumber = pendingVerses[nextIndex++];
        final path = await _teacherVerseAudioPath(readerKey, verseNumber);
        final target = File(path);
        await target.parent.create(recursive: true);
        final partPath = '$path.part';
        final partFile = File(partPath);
        final globalVerseNumber = firstGlobalVerseNumber + verseNumber - 1;
        final url =
            'https://cdn.islamic.network/quran/audio/${_bitrateForReader(readerKey)}/${_editionForReader(readerKey)}/$globalVerseNumber.mp3';

        try {
          for (var attempt = 1; attempt <= 3; attempt++) {
            try {
              if (await partFile.exists()) await partFile.delete();
              await dio.download(
                url,
                partPath,
                cancelToken: _downloadCancelToken,
              );
              if (!await partFile.exists() || await partFile.length() == 0) {
                throw StateError(
                    'Downloaded empty audio for verse $verseNumber');
              }
              if (await target.exists()) await target.delete();
              await partFile.rename(path);
              break;
            } catch (_) {
              if (attempt == 3 ||
                  (_downloadCancelToken?.isCancelled ?? false)) {
                rethrow;
              }
              await Future.delayed(Duration(milliseconds: attempt * 250));
            }
          }
          completed++;
          onProgress(completed, total);
        } catch (error, stackTrace) {
          if (firstError == null) {
            firstError = error;
            firstStackTrace = stackTrace;
          }
        }
      }
    }

    final workerCount = min(5, pendingVerses.length);
    await Future.wait(List.generate(workerCount, (_) => worker()));
    if (_downloadCancelToken?.isCancelled ?? false) {
      throw StateError('Verse audio download was cancelled');
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError!, firstStackTrace!);
    }
  }

  void _showPrimarySnackBar(String message, {Duration? duration}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _primaryColor,
        content: Directionality(
          textDirection:
              Globals.languageState! ? TextDirection.ltr : TextDirection.rtl,
          child: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        duration: duration ?? const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _initializeMediaNotificationChannel() async {
    const androidChannel = AndroidNotificationChannel(
      'media_controls',
      'Media Controls',
      description: 'Media playback controls',
      importance: Importance.low,
      showBadge: false,
      playSound: false,
      enableVibration: false,
    );

    await _notificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(androidChannel);
  }

  Future<void> _showMediaNotification() async {
    final readerName = _selectedReaderKey != null
        ? _audioReaders.firstWhere((r) => r['key'] == _selectedReaderKey,
            orElse: () => {'ar': '', 'en': ''})[isEnglish ? 'en' : 'ar']
        : '';

    final androidDetails = AndroidNotificationDetails(
      'media_controls',
      'Media Controls',
      channelDescription: 'Media playback controls',
      icon: '@mipmap/ic_launcher',
      color: _primaryColor,
      importance: Importance.low,
      priority: Priority.low,
      showProgress: true,
      maxProgress: _duration.inSeconds,
      progress: _position.inSeconds,
      ongoing: true,
      autoCancel: false,
      actions: [
        const AndroidNotificationAction('pause_action', 'Pause'),
        const AndroidNotificationAction('stop_action', 'Stop'),
      ],
      styleInformation: const MediaStyleInformation(),
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      category: AndroidNotificationCategory.transport,
    );

    final details = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      id: _mediaNotificationId,
      title: isEnglish ? 'Holy Quran' : 'القرآن الكريم',
      body:
          '${isEnglish ? widget.surahName : widget.arabicName}\n${isEnglish ? 'Reciter' : 'القارئ'}: $readerName',
      notificationDetails: details,
    );
  }

  Future<void> _updateMediaNotification() async {
    final readerName = _selectedReaderKey != null
        ? _audioReaders.firstWhere((r) => r['key'] == _selectedReaderKey,
            orElse: () => {'ar': '', 'en': ''})[isEnglish ? 'en' : 'ar']
        : '';

    final currentPosition = _formatDuration(_position);
    final totalDuration = _formatDuration(_duration);

    final androidDetails = AndroidNotificationDetails(
      'media_controls',
      'Media Controls',
      channelDescription: 'Media playback controls',
      icon: '@mipmap/ic_launcher',
      color: _primaryColor,
      importance: Importance.low,
      priority: Priority.low,
      showProgress: true,
      maxProgress: _duration.inSeconds,
      progress: _position.inSeconds,
      ongoing: true,
      autoCancel: false,
      actions: [
        const AndroidNotificationAction('pause_action', 'Pause'),
        const AndroidNotificationAction('stop_action', 'Stop'),
      ],
      styleInformation: const MediaStyleInformation(),
      largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      category: AndroidNotificationCategory.transport,
    );

    final details = NotificationDetails(android: androidDetails);

    await _notificationsPlugin.show(
      id: _mediaNotificationId,
      title: isEnglish ? 'Holy Quran' : 'القرآن الكريم',
      body:
          '${isEnglish ? widget.surahName : widget.arabicName}\n${isEnglish ? 'Reciter' : 'القارئ'}: $readerName\n$currentPosition / $totalDuration',
      notificationDetails: details,
    );
  }

  Future<void> _hideMediaNotification() async {
    await _notificationsPlugin.cancel(id: _mediaNotificationId);
  }

  Future<void> _initializeNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    final initSettings = InitializationSettings(android: androidInit);

    await _notificationsPlugin.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        if (response.actionId != null) {
          _handleNotificationAction(response.actionId!);
        }
      },
    );
  }

  Future<void> _handleNotificationAction(String action) async {
    switch (action) {
      case 'pause_action':
        await _pauseSurah();
        break;
      case 'stop_action':
        await _stopSurah();
        break;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _isKhatmaSession = widget.openSource == 'khatma';

    // Initialize position saving flags based on open source
    _shouldSavePosition = _isKhatmaSession;
    _allowPositionSaving = _isKhatmaSession;

    // Load saved positions
    _loadTeacherPosition();
    _loadMemorizationPosition();

    // DEBUG: Log initialization
    print('🚀 DEBUG: initState - openSource: ${widget.openSource}');
    print('🚀 DEBUG: initState - _shouldSavePosition: $_shouldSavePosition');
    print('🚀 DEBUG: initState - _allowPositionSaving: $_allowPositionSaving');
    print(
        '🚀 DEBUG: initState - targetVerseNumber: ${widget.targetVerseNumber}');

    _initializeWithKhatmaGate();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light.copyWith(
      statusBarColor: _primaryColor,
      systemNavigationBarColor: _cardColor,
    ));
    _setupAudioListeners();
    _setupTeacherAudioListener();
    _initializeNotifications();
    _initializeMediaNotificationChannel();
    _checkIfDownloaded();
    _loadAutoScrollSpeed();
    _setupMemorizationListeners();
    _searchController.addListener(() => _onSearchChanged());
  }

  void _setupMemorizationListeners() {
    MemorizationService.onStatusChanged = (status) {
      if (!mounted) return;
      print('[Memorization] Global status: $status');
      if (_isTeacherMode) {
        if (status == 'done' || status == 'notListening') {
          _teacherEvaluate();
        }
        return;
      }
      if (!_isMemorizationMode || _isCompletingMemorization) {
        return;
      }

      if (status == 'done' || status == 'notListening') {
        // Flush any remaining words from this recognition session, then resume seamlessly
        if (_recognizedText != null && _recognizedText!.trim().isNotEmpty) {
          _silenceTimer?.cancel();
          _processGuidedVerse(flushCurrent: true);
        }
        if (_isMemorizationMode && !_isCompletingMemorization) {
          _scheduleListeningRestart(immediate: true);
        }
      }
    };

    MemorizationService.onErrorOccurred = (error) {
      if (!mounted) return;
      print('[Memorization] Global error: $error');
      if (_isTeacherMode) {
        if (_teacherListening) {
          _teacherScheduleListeningRetry();
        }
        return;
      }
      if (!_isMemorizationMode || _isCompletingMemorization) {
        return;
      }
      // Silently restart listening on errors — no snackbar interruptions
      _scheduleListeningRestart();
    };

    // Sound level listener for audio visualization
    MemorizationService.onSoundLevelChanged = (level) {
      if (!mounted) return;
      final active = _isMemorizationMode
          ? _isRecording
          : (_isTeacherMode && _teacherListening);
      if (!active) return;
      setState(() {
        _soundLevel = level;
        // Keep history for waveform (last 20 values)
        _soundHistory.add(level);
        if (_soundHistory.length > 20) {
          _soundHistory.removeAt(0);
        }
      });
    };
  }

  void _scheduleListeningRestart({bool immediate = false}) {
    _restartDebounceTimer?.cancel();
    _restartDebounceTimer =
        Timer(Duration(milliseconds: immediate ? 100 : 300), () {
      if (!mounted || !_isMemorizationMode || _isCompletingMemorization) {
        return;
      }
      if (!_isRestarting) {
        _isRestarting = true;
        _startRecording().then((_) {
          _isRestarting = false;
        });
      }
    });
  }

  void _startWaveformAnimation() {
    // Don't restart if already running - keeps waveform smooth during recognition restarts
    if (_waveformTimer != null && _waveformTimer!.isActive) return;

    _waveformTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!mounted || (!_isMemorizationMode && !_isTeacherMode)) {
        timer.cancel();
        _waveformTimer = null;
        return;
      }
      setState(() {
        // Generate realistic-looking waveform values
        final baseLevel = 0.3 + (Random().nextDouble() * 0.5); // 0.3 to 0.8
        final variation = (Random().nextDouble() - 0.5) * 0.3; // -0.15 to 0.15
        final level = (baseLevel + variation).clamp(0.1, 1.0);

        _soundLevel = level;
        _soundHistory.add(level);
        if (_soundHistory.length > 20) {
          _soundHistory.removeAt(0);
        }
      });
    });
  }

  void _stopWaveformAnimation() {
    _waveformTimer?.cancel();
    _waveformTimer = null;
  }

  Future<String?> _pickReaderKey() async {
    final selectedKey = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Directionality(
          textDirection: isEnglish ? TextDirection.ltr : TextDirection.rtl,
          child: Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 520),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _primaryColor,
                    _primaryColor.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -20,
                    right: -20,
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.1),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -15,
                    left: -15,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.08),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.record_voice_over,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                isEnglish ? 'Choose reciter' : 'اختر القارئ',
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 4,
                                      offset: const Offset(1, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Flexible(
                          child: ListView.builder(
                            shrinkWrap: true,
                            itemCount: _audioReaders.length,
                            itemBuilder: (context, index) {
                              final reader = _audioReaders[index];
                              final key = reader['key']!;
                              final label =
                                  isEnglish ? reader['en']! : reader['ar']!;
                              final isSelected = _selectedReaderKey == key;

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Material(
                                  color: Colors.white.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  child: FutureBuilder<String?>(
                                    future: _getLocalPathForReader(key),
                                    builder: (context, snapshot) {
                                      final isDownloadedForReader =
                                          snapshot.connectionState ==
                                                  ConnectionState.done &&
                                              snapshot.data != null;

                                      return InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () =>
                                            Navigator.of(context).pop(key),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 12),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  label,
                                                  style: GoogleFonts.getFont(
                                                    fontFamily,
                                                    color: Colors.white,
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              if (snapshot.connectionState ==
                                                      ConnectionState.done &&
                                                  isDownloadedForReader)
                                                const Icon(
                                                  Icons.check_circle,
                                                  color: Colors.white,
                                                ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (selectedKey == null) return null;
    _selectedReaderKey = selectedKey;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_readerPrefsKey(), selectedKey);

    return selectedKey;
  }

  Future<String?> _getLocalPathForReader(String readerKey) async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_audioPrefsKey(readerKey));
    if (path == null) return null;
    final file = File(path);
    if (await file.exists()) return path;
    await prefs.remove(_audioPrefsKey(readerKey));
    return null;
  }

  Future<void> _initializeWithKhatmaGate() async {
    if (_isKhatmaSession) {
      final prefs = await SharedPreferences.getInstance();
      final state = prefs.getString('khatma_state') ??
          ((prefs.getBool('khatma_enabled') ?? false) ? 'active' : 'inactive');
      if (state != 'active') {
        _shouldSavePosition = false;
        _allowPositionSaving = false;
      } else {
        _shouldSavePosition = true;
        _allowPositionSaving = true;
      }
    } else {
      // For non-khatma sessions, allow position saving for manual bookmarks
      _shouldSavePosition = true;
      _allowPositionSaving =
          false; // Don't auto-save, only manual bookmark saves
    }

    await _initialize();
  }

  // Memorization methods
  Future<void> _startMemorizationMode() async {
    await _startMemorizationModeInternal(null);
  }

  Future<void> _startMemorizationFromVerse(int verseIndex) async {
    await _startMemorizationModeInternal(verseIndex);
  }

  Future<void> _startMemorizationModeInternal(int? startVerseIndex) async {
    if (_isTeacherMode) {
      await _stopTeacherMode();
    }
    // Show info dialog on first time (includes internet warning)
    await _showMemorizationInfoDialog();

    // Load saved memorization position
    await _loadMemorizationPosition();

    // Check microphone permission
    final status = await Permission.microphone.status;
    if (!status.isGranted) {
      final result = await Permission.microphone.request();
      if (!result.isGranted) {
        _showPermissionDialog();
        return;
      }
    }

    // Initialize memorization service
    if (!_isMemorizationInitialized) {
      final initialized = await MemorizationService.initialize();
      if (!initialized) {
        _showMemorizationErrorDialog();
        return;
      }
      _isMemorizationInitialized = true;
    }

    // Determine the starting verse index
    int startIndex = 0;
    if (startVerseIndex != null) {
      // Use the provided verse index (from verse options or restart)
      startIndex = startVerseIndex;
      _lastRecitedVerseIndex = null; // Fresh session - nothing recited yet
    } else if (_lastMemorizationVerseIndex != null &&
        _lastMemorizationVerseIndex! > 0) {
      // Resume from last memorization position
      startIndex = _lastMemorizationVerseIndex!;
    } else {
      // Default: start from first verse on current page
      final currentPageVerses = _pageItemsForIndex(_currentPage);
      if (currentPageVerses.isNotEmpty && verses != null) {
        startIndex = verses!.indexOf(currentPageVerses.first);
        if (startIndex < 0) startIndex = 0;
      }
    }

    _normalizedSurahVerseWords = (verses ?? const <Verse>[])
        .map((v) => MemorizationService.normalizeAndSplitWords(v.textUthmani))
        .toList();
    _errorBannerTimer?.cancel();

    setState(() {
      _isMemorizationMode = true;
      _isVerifying = false;
      _showMemorizationResult = false;
      _showErrorIndicator = false;
      _recognizedText = null;
      _similarityScore = 0.0;
      _currentMemorizationVerseIndex = startIndex;
      _memorizationStartIndex = startIndex; // Track starting point
      _memorizedVerseIndices.clear();
      _incorrectVerseIndices.clear();
      _lastIncorrectVerseNumber = null;
      _processedSpokenWordCount = 0;
      _guidedBaselineWordCount = 0;
      _guidedBaselineText = null;
      _isCompletingMemorization = false;
      _isProcessingContinuousResult = false;
      _soundHistory.clear(); // Clear waveform history only when starting fresh
      // بدء أنيميشن اختفاء الآيات تدريجياً
      _memorizationHideStartTime = DateTime.now();
      _verseRevealStartTimes.clear();
      _lastSnackbarTime = null; // Reset snackbar debounce when starting fresh
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPageControllerToCurrentPage();
    });

    _ensureFadeTimer();

    // Mute system beep sounds when recognizer starts/stops
    await MemorizationService.muteSystemBeep();

    // Start listening immediately
    _startRecording();
  }

  Future<void> _startRecording() async {
    if (!mounted || !_isMemorizationMode || _isCompletingMemorization) return;

    _silenceTimer?.cancel();
    _restartDebounceTimer?.cancel();

    setState(() {
      _isRecording = true;
      _recognizedText = null;
      _processedSpokenWordCount = 0;
      _guidedBaselineWordCount = 0;
      _guidedBaselineText = null;
      _soundLevel = 0.0;
      // Don't clear _soundHistory here - keep it smooth during restarts
    });

    // Start simulated waveform animation (speech_to_text doesn't provide sound levels on Android)
    _startWaveformAnimation();

    final success = await MemorizationService.startListening(
      onResult: (text, isFinal) {
        if (!mounted || !_isMemorizationMode || _isCompletingMemorization) {
          return;
        }
        _recognizedText = text;
        _silenceTimer?.cancel();

        // Verify the current verse as the user speaks
        _processGuidedVerse(flushCurrent: isFinal);

        if (isFinal) {
          if (_isMemorizationMode && !_isCompletingMemorization) {
            _scheduleListeningRestart(immediate: true);
          }
          return;
        }

        // If user pauses briefly with unconsumed words, flush current verse without stopping mic
        _silenceTimer = Timer(const Duration(milliseconds: 1500), () {
          if (mounted && _isMemorizationMode && !_isCompletingMemorization) {
            _processGuidedVerse(flushCurrent: true);
          }
        });
      },
      onListeningStart: () {
        if (!mounted || !_isMemorizationMode) return;
        setState(() {
          _isRecording = true;
        });
      },
      onError: (error) {
        print('[Memorization] Listen error callback: $error');
        if (!mounted || !_isMemorizationMode || _isCompletingMemorization) {
          return;
        }
        _scheduleListeningRestart();
      },
    );

    if (!success) {
      if (mounted && _isMemorizationMode && !_isCompletingMemorization) {
        _scheduleListeningRestart();
      }
    }
  }

  void _navigateMemorizationToVersePage(int verseIndex) {
    if (verses == null || verseIndex < 0 || verseIndex >= verses!.length) {
      return;
    }
    final targetVerse = verses![verseIndex];
    final currentPageVerses = _pageItemsForIndex(_currentPage);
    if (currentPageVerses.contains(targetVerse)) return;

    final maxPage = _maxPageIndexForCurrentList();
    int? targetPage;
    for (int p = _currentPage + 1; p <= maxPage; p++) {
      if (_pageItemsForIndex(p).contains(targetVerse)) {
        targetPage = p;
        break;
      }
    }
    if (targetPage == null) return;

    setState(() {
      _currentPage = targetPage!;
      _isWaitingAtStart = true;
      _waitStartTime = DateTime.now();
    });
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        _pageViewIndexForRealPage(targetPage),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    }
    final controller = _scrollControllerForPage(targetPage);
    if (controller.hasClients) {
      controller.jumpTo(0.0);
    }
  }

  /// Verse-by-verse verification: the app waits for the user to recite the
  /// current verse, verifies it once they pause or finish, then either
  /// advances to the next verse or asks them to respeak the same one.
  void _processGuidedVerse({required bool flushCurrent}) {
    print(
        '[Guided] called flush=$flushCurrent idx=$_currentMemorizationVerseIndex '
        'mode=$_isMemorizationMode completing=$_isCompletingMemorization '
        'processing=$_isProcessingContinuousResult '
        'recognizedLen=${_recognizedText?.length} '
        'baseline=$_guidedBaselineWordCount');
    if (!mounted ||
        !_isMemorizationMode ||
        _isCompletingMemorization ||
        _isProcessingContinuousResult ||
        verses == null ||
        verses!.isEmpty ||
        _normalizedSurahVerseWords.isEmpty) {
      print('[Guided] aborted by guard');
      return;
    }

    final verseIdx = _currentMemorizationVerseIndex;
    if (verseIdx >= verses!.length) {
      print('[Guided] aborted: index past end');
      return;
    }

    final spokenText = _recognizedText?.trim() ?? '';
    if (spokenText.isEmpty) {
      print('[Guided] aborted: empty recognized text');
      return;
    }

    final allSpokenWords =
        MemorizationService.normalizeAndSplitWords(spokenText);

    // The recognizer can restart its session mid-listening, resetting
    // recognizedWords to a fresh string. If the text no longer starts with
    // what we already consumed, the word cursor is stale — reset it.
    final baseText = _guidedBaselineText;
    if (baseText != null &&
        baseText.isNotEmpty &&
        !spokenText.startsWith(baseText)) {
      print('[Guided] recognized text reset — clearing baseline '
          '(baseline=$_guidedBaselineWordCount words)');
      _guidedBaselineWordCount = 0;
      _guidedBaselineText = null;
    }

    final available = allSpokenWords.length - _guidedBaselineWordCount;
    print('[Guided] allSpoken=${allSpokenWords.length} available=$available');
    if (available <= 0) return;

    final verseWords = _normalizedSurahVerseWords[verseIdx];
    if (verseWords.isEmpty) {
      // Skip empty entries defensively
      setState(() => _currentMemorizationVerseIndex++);
      return;
    }

    // Score only the words spoken for this verse attempt (plus a small
    // allowance for extra words like "ameen" or basmala).
    final take = (verseWords.length + 6).clamp(1, available);
    final slice = allSpokenWords.sublist(
        _guidedBaselineWordCount, _guidedBaselineWordCount + take);
    final score = MemorizationService.calculateSimilarity(
        verses![verseIdx].textUthmani, slice.join(' '));

    // Accept only when the recognizer has delivered the full verse —
    // accepting early leaks the verse's tail words into the next verse's
    // attempt and produces false "incorrect" judgments. Any attempt that
    // stops before the full verse (silence flush) is treated the same as
    // an incorrect recitation.
    final heardEnough = available >= verseWords.length;
    final overrun = available > verseWords.length + 12;

    print('[Memorization] Guided verse ${verseIdx + 1}: score=$score '
        'available=$available verseWords=${verseWords.length} '
        'flush=$flushCurrent');

    _isProcessingContinuousResult = true;
    try {
      if (score >= 65.0 && heardEnough) {
        // Correct — consume the attempt words and advance to next verse
        final now = DateTime.now();
        final consumed =
            (_guidedBaselineWordCount + take).clamp(0, allSpokenWords.length);
        setState(() {
          _memorizedVerseIndices.add(verseIdx);
          _incorrectVerseIndices.remove(verseIdx);
          _verseRevealStartTimes[verseIdx] = now;
          _lastRecitedVerseIndex = verseIdx;
          _lastIncorrectVerseNumber = null;
          _showErrorIndicator = false;
          _processedSpokenWordCount = consumed;
          _guidedBaselineWordCount = consumed;
          _guidedBaselineText = spokenText;
          _currentMemorizationVerseIndex = verseIdx + 1;
        });
        _ensureFadeTimer();

        MemorizationService.saveMemorizationProgress(
          surahId: widget.surahId.toString(),
          verseNumber: verses![verseIdx].id,
          similarity: score,
          recognizedText: spokenText,
        );

        print('[Memorization] Verse ${verseIdx + 1} correct — advancing');

        if (_currentMemorizationVerseIndex >= verses!.length) {
          // Reached the end of the surah — complete after brief reveal
          _isCompletingMemorization = true;
          _silenceTimer?.cancel();
          _restartDebounceTimer?.cancel();
          _resultDisplayTimer?.cancel();
          _resultDisplayTimer =
              Timer(const Duration(milliseconds: 700), () async {
            if (!mounted || !_isMemorizationMode) return;
            await _stopMemorizationMode(clearProgress: true);
            if (mounted) {
              _showMemorizationResultDialog();
            }
          });
        } else {
          _navigateMemorizationToVersePage(_currentMemorizationVerseIndex);
        }
      } else if ((flushCurrent && available >= 1) || overrun) {
        // The attempt stopped before completing the verse, diverged
        // from it, or a full-length attempt scored too low — mark
        // incorrect, discard the attempt words, and ask to respeak.
        setState(() {
          _incorrectVerseIndices.add(verseIdx);
          _memorizedVerseIndices.remove(verseIdx);
          _lastIncorrectVerseNumber = verseIdx + 1;
          _showErrorIndicator = true;
          _processedSpokenWordCount = allSpokenWords.length;
          _guidedBaselineWordCount = allSpokenWords.length;
          _guidedBaselineText = spokenText;
        });

        _errorBannerTimer?.cancel();
        _errorBannerTimer = Timer(const Duration(seconds: 2), () {
          if (mounted && _isMemorizationMode) {
            setState(() {
              _lastIncorrectVerseNumber = null;
              _showErrorIndicator = false;
            });
          }
        });

        print('[Memorization] Verse ${verseIdx + 1} incorrect — respeak');
      }
      // Otherwise the attempt is still in progress — keep listening.
    } finally {
      _isProcessingContinuousResult = false;
    }
  }

  /// Shows the end-of-surah result: if any verses were recited
  /// incorrectly they are listed so the user knows which ones to review.
  void _showMemorizationResultDialog() {
    final isEnglish = Globals.languageState!;
    final wrong = _incorrectVerseIndices.toList()..sort();
    if (wrong.isEmpty) {
      _showCompletionDialog();
      return;
    }

    final wrongLabels = wrong
        .map((i) => isEnglish ? '${i + 1}' : _toArabicNumber(i + 1, false))
        .join(isEnglish ? ', ' : '، ');

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: 260),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _primaryColor,
                  _primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.error_outline,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEnglish ? 'Recitation Finished' : 'انتهت التلاوة',
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isEnglish
                        ? 'You were not fully successful — these verses need review:'
                        : 'لم تكن متقناً تماماً — هذه الآيات تحتاج مراجعة:',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      isEnglish
                          ? 'Verses: $wrongLabels'
                          : 'الآيات: $wrongLabels',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.getFont(
                        fontFamily,
                        color: const Color(0xFFFFD54F),
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white70),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(
                            isEnglish ? 'Close' : 'إغلاق',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: _primaryColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            final firstWrong = wrong.first;
                            Navigator.pop(dialogContext);
                            _startMemorizationFromVerse(firstWrong);
                          },
                          child: Text(
                            isEnglish ? 'Review them' : 'راجعها',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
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
  }

  Future<void> _stopMemorizationMode({bool clearProgress = false}) async {
    _silenceTimer?.cancel();
    _restartDebounceTimer?.cancel();
    _resultDisplayTimer?.cancel();
    _errorBannerTimer?.cancel();
    _fadeTimer?.cancel();
    _fadeTimer = null;
    _stopWaveformAnimation();

    // Save last memorization position before stopping
    if (clearProgress) {
      _lastMemorizationVerseIndex = null;
      _lastRecitedVerseIndex = null;
    } else {
      final maxIdx = (verses?.length ?? 1) - 1;
      _lastMemorizationVerseIndex =
          _currentMemorizationVerseIndex.clamp(0, maxIdx < 0 ? 0 : maxIdx);
    }
    await _saveMemorizationPosition();

    await MemorizationService.stopListening();
    await MemorizationService.unmuteSystemBeep();
    if (mounted) {
      setState(() {
        _isMemorizationMode = false;
        _isRecording = false;
        _isVerifying = false;
        _showMemorizationResult = false;
        _showErrorIndicator = false;
        _isCompletingMemorization = false;
        _isProcessingContinuousResult = false;
        _lastIncorrectVerseNumber = null;
        _processedSpokenWordCount = 0;
        _guidedBaselineWordCount = 0;
        _guidedBaselineText = null;
        _soundLevel = 0.0;
        _soundHistory.clear();
        _recognizedText = null;
        _similarityScore = 0.0;
        _memorizationHideStartTime = null;
        _verseRevealStartTimes.clear();
        _lastSnackbarTime = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncPageControllerToCurrentPage();
      });
    }
  }

  Future<void> _saveMemorizationPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('memorization_last_verse_${widget.surahId}',
          _lastMemorizationVerseIndex ?? -1);
      await prefs.setInt('memorization_last_recited_${widget.surahId}',
          _lastRecitedVerseIndex ?? -1);
      await prefs.setInt('memorization_start_verse_${widget.surahId}',
          _memorizationStartIndex);
    } catch (e) {
      print('[Memorization] Error saving position: $e');
    }
  }

  Future<void> _loadMemorizationPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastVerse =
          prefs.getInt('memorization_last_verse_${widget.surahId}');
      _lastMemorizationVerseIndex =
          (lastVerse == null || lastVerse < 0) ? null : lastVerse;
      final lastRecited =
          prefs.getInt('memorization_last_recited_${widget.surahId}');
      _lastRecitedVerseIndex =
          (lastRecited == null || lastRecited < 0) ? null : lastRecited;
      _memorizationStartIndex =
          prefs.getInt('memorization_start_verse_${widget.surahId}') ?? 0;
    } catch (e) {
      print('[Memorization] Error loading position: $e');
    }
  }

  Future<void> _loadTeacherPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastVerse = prefs.getInt('$_teacherLastVerseKey${widget.surahId}');
      _teacherLastVerseIndex =
          (lastVerse == null || lastVerse < 0) ? null : lastVerse;
      final lastRecited =
          prefs.getInt('$_teacherLastRecitedKey${widget.surahId}');
      _teacherLastRecitedIndex =
          (lastRecited == null || lastRecited < 0) ? null : lastRecited;
    } catch (e) {
      print('[Teacher] Error loading position: $e');
    }
  }

  Future<void> _saveTeacherPosition() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('$_teacherLastVerseKey${widget.surahId}',
          _teacherLastVerseIndex ?? -1);
      await prefs.setInt('$_teacherLastRecitedKey${widget.surahId}',
          _teacherLastRecitedIndex ?? -1);
    } catch (e) {
      print('[Teacher] Error saving position: $e');
    }
  }

  Future<void> _startTeacherFromVerse(int verseIndex) async {
    setState(() {
      _teacherLastVerseIndex = verseIndex;
      _teacherLastRecitedIndex = null;
      _teacherVerseIndex = verseIndex;
    });
    await _saveTeacherPosition();
    await _startTeacherMode(skipInfoDialog: true);
  }

  Future<bool> _showTeacherResumeDialog() async {
    final isEnglish = Globals.languageState!;

    final resumeIndex = _teacherLastVerseIndex;
    final lastRecitedIndex = _teacherLastRecitedIndex;
    final hasResume = resumeIndex != null && resumeIndex >= 0;
    final hasRecited = lastRecitedIndex != null && lastRecitedIndex >= 0;

    if (!hasResume && !hasRecited) {
      _showPrimarySnackBar(
          isEnglish ? 'No saved progress' : 'لا يوجد تقدم محفوظ');
      return false;
    }

    String verseTextAt(int index) {
      if (verses == null || index < 0 || index >= verses!.length) return '';
      return verses![index].textUthmani;
    }

    final shouldResume = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: 280),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryColor,
                  primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                // Decorative pattern
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15,
                  left: -15,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),

                // Main content
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with icon and title
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.history,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              isEnglish ? 'Resume Teacher' : 'استئناف المعلم',
                              style: GoogleFonts.getFont(
                                fontFamily,
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 4,
                                    offset: const Offset(1, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 20),

                      // Last recited verse
                      if (hasRecited) ...[
                        _buildResumeVerseBox(
                          isEnglish: isEnglish,
                          label: isEnglish
                              ? 'Last verse you recited:'
                              : 'آخر آية سمعتها:',
                          verseNumber: lastRecitedIndex! + 1,
                          verseText: verseTextAt(lastRecitedIndex!),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Next verse to recite - number only so it isn't spoiled
                      if (hasResume) ...[
                        _buildResumeVerseBox(
                          isEnglish: isEnglish,
                          label: isEnglish
                              ? 'You will resume from:'
                              : 'هتكمّل من:',
                          verseNumber: resumeIndex! + 1,
                          verseText: '',
                          isNextVerse: true,
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Resume button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () {
                            setState(() {
                              _teacherVerseIndex = _teacherLastVerseIndex ?? 0;
                            });
                            Navigator.pop(dialogContext, true);
                          },
                          child: Text(
                            isEnglish ? 'Resume' : 'استئناف',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Start from beginning button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.2),
                          ),
                        ),
                        child: TextButton(
                          onPressed: () async {
                            setState(() {
                              _teacherLastVerseIndex = null;
                              _teacherLastRecitedIndex = null;
                              _teacherVerseIndex = 0;
                            });
                            await _saveTeacherPosition();
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          },
                          child: Text(
                            isEnglish
                                ? 'Restart from Beginning'
                                : 'إعادة من البداية',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white.withOpacity(0.8),
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ],
            ),
          )
              .animate()
              .slideY(
                  begin: 1.0,
                  end: 0.0,
                  duration: 500.ms,
                  curve: Curves.elasticOut)
              .fadeIn(duration: 500.ms),
        );
      },
    );
    return shouldResume ?? false;
  }

  // ==================== Quran Teacher Mode (مصحف المعلم) ====================

  void _setupTeacherAudioListener() {
    _teacherAudioPlayer.onPlayerComplete.listen((_) {
      print('[Teacher] Audio playback completed');
      if (mounted &&
          _isTeacherMode &&
          _teacherAwaitingAudio &&
          !_teacherListening &&
          !_teacherEvaluating) {
        // Clear the awaiting flag BEFORE calling startListening,
        // because _teacherStartListening guards on it.
        setState(() => _teacherAwaitingAudio = false);
        // Teacher finished reciting — hide the verse for the user's turn
        _setTeacherVerseHidden(true);
        _teacherStartListening();
      } else {
        print('[Teacher] Complete ignored '
            '(mounted=$mounted, mode=$_isTeacherMode, '
            'awaiting=$_teacherAwaitingAudio, listening=$_teacherListening, '
            'evaluating=$_teacherEvaluating)');
      }
    });
    _teacherAudioPlayer.onPlayerStateChanged.listen((state) {
      print('[Teacher] Player state: $state');
    });
  }

  Future<void> _toggleTeacherMode() async {
    if (_isTeacherMode) {
      await _stopTeacherMode();
    } else {
      await _startTeacherMode();
    }
  }

  Future<void> _startTeacherMode({bool skipInfoDialog = false}) async {
    if (_isMemorizationMode) {
      await _stopMemorizationMode();
    }
    if (verses == null || verses!.isEmpty) return;

    // Show info dialog on first time (includes internet warning and explanation of save/resume)
    if (!skipInfoDialog) {
      await _showTeacherInfoDialog();
      if (!mounted) return;
    }

    // Check for saved progress and show resume dialog (like tasme3)
    if (!skipInfoDialog &&
        (_teacherLastVerseIndex != null || _teacherLastRecitedIndex != null)) {
      final shouldStart = await _showTeacherResumeDialog();
      if (!mounted || !shouldStart) return;
    }

    // Same reader dialog used for verse playback
    final readerKey = await _pickVerseReaderKey();
    print('[Teacher] Reader picked: $readerKey');
    if (readerKey == null || !mounted) return;

    // Check microphone permission
    final status = await Permission.microphone.status;
    if (!status.isGranted) {
      final result = await Permission.microphone.request();
      if (!result.isGranted) {
        _showPermissionDialog();
        return;
      }
    }

    if (!_isMemorizationInitialized) {
      final initialized = await MemorizationService.initialize();
      if (!initialized) {
        _showMemorizationErrorDialog();
        return;
      }
      _isMemorizationInitialized = true;
    }

    await MemorizationService.muteSystemBeep();

    setState(() {
      _isTeacherMode = true;
      _teacherVerseIndex = _teacherLastVerseIndex ?? 0;
      _teacherReaderKey = readerKey;
      _teacherListening = false;
      _teacherAwaitingAudio = false;
      _teacherEvaluating = false;
      _teacherHeardText = '';
      _soundHistory.clear();
      _teacherVerseHidden = false;
      _teacherVerseAnimStart = null;
    });

    print('[Teacher] Mode started, playing verse index $_teacherVerseIndex');
    await _teacherPlayCurrentVerse();
  }

  Future<void> _teacherPlayCurrentVerse() async {
    print('[Teacher] playCurrentVerse called (index=$_teacherVerseIndex)');
    if (!mounted ||
        !_isTeacherMode ||
        verses == null ||
        _teacherVerseIndex < 0 ||
        _teacherVerseIndex >= verses!.length) {
      print('[Teacher] playCurrentVerse aborted by guard');
      return;
    }

    _teacherSilenceTimer?.cancel();
    _teacherRetryTimer?.cancel();
    await MemorizationService.stopListening();
    await _teacherAudioPlayer.stop();

    setState(() {
      _teacherListening = false;
      _teacherAwaitingAudio = true;
      _teacherEvaluating = false;
      _teacherHeardText = '';
    });

    final readerKey = _teacherReaderKey;
    if (readerKey == null) return;

    final globalVerseNumber =
        await _getGlobalVerseNumber(widget.surahId, _teacherVerseIndex + 1);
    if (!mounted || !_isTeacherMode) return;

    final edition = _editionForReader(readerKey);
    final bitrate = _bitrateForReader(readerKey);
    final verseUrl =
        'https://cdn.islamic.network/quran/audio/$bitrate/$edition/$globalVerseNumber.mp3';

    final localVersePath =
        await _teacherVerseAudioPath(readerKey, _teacherVerseIndex + 1);
    final localVerseFile = File(localVersePath);
    final hasLocalVerse =
        await localVerseFile.exists() && await localVerseFile.length() > 0;
    if (!mounted || !_isTeacherMode) return;
    if (hasLocalVerse) {
      print('[Teacher] Playing local verse audio: $localVersePath');
      await _teacherAudioPlayer.play(DeviceFileSource(localVersePath));
    } else {
      print('[Teacher] Playing verse audio: $verseUrl');
      await _teacherAudioPlayer.play(UrlSource(verseUrl));
    }
    print('[Teacher] play() call completed');
  }

  Future<void> _teacherStartListening() async {
    print('[Teacher] startListening called '
        '(mounted=$mounted, mode=$_isTeacherMode, '
        'listening=$_teacherListening, evaluating=$_teacherEvaluating, '
        'awaiting=$_teacherAwaitingAudio, verses=${verses?.length}, '
        'index=$_teacherVerseIndex)');
    if (!mounted ||
        !_isTeacherMode ||
        _teacherListening ||
        _teacherEvaluating ||
        _teacherAwaitingAudio ||
        verses == null ||
        _teacherVerseIndex >= verses!.length) {
      print('[Teacher] startListening aborted by guard');
      return;
    }

    setState(() {
      _teacherListening = true;
      _teacherAwaitingAudio = false;
      _teacherHeardText = '';
    });
    _startWaveformAnimation();

    final success = await MemorizationService.startListening(
      onResult: (text, isFinal) {
        if (!mounted || !_isTeacherMode) return;
        print('[Teacher] Recognized: "$text" (final: $isFinal)');
        _teacherHeardText = text;
        _teacherSilenceTimer?.cancel();
        if (isFinal) {
          _teacherEvaluate();
          return;
        }
        // User paused — evaluate after a short silence
        _teacherSilenceTimer =
            Timer(const Duration(milliseconds: 1200), _teacherEvaluate);
      },
      onListeningStart: () {
        if (!mounted || !_isTeacherMode) return;
        setState(() => _teacherListening = true);
      },
      onError: (error) {
        print('[Teacher] Listen error: $error');
        if (!mounted || !_isTeacherMode) return;
        _teacherScheduleListeningRetry();
      },
    );

    print('[Teacher] startListening result: $success');
    if (!success && mounted && _isTeacherMode) {
      _teacherScheduleListeningRetry();
    }
  }

  void _teacherScheduleListeningRetry() {
    print('[Teacher] Scheduling listening retry in 800ms');
    _teacherRetryTimer?.cancel();
    _teacherRetryTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted &&
          _isTeacherMode &&
          !_teacherAwaitingAudio &&
          !_teacherEvaluating) {
        _teacherStartListening();
      }
    });
  }

  Future<void> _teacherEvaluate() async {
    print('[Teacher] evaluate called '
        '(evaluating=$_teacherEvaluating, awaiting=$_teacherAwaitingAudio, '
        'heard="$_teacherHeardText")');
    if (!mounted ||
        !_isTeacherMode ||
        _teacherEvaluating ||
        _teacherAwaitingAudio ||
        verses == null ||
        _teacherVerseIndex >= verses!.length) {
      return;
    }

    _teacherSilenceTimer?.cancel();
    final heard = _teacherHeardText.trim();
    print('[Teacher] Heard text: "$heard"');

    if (heard.isEmpty) {
      print('[Teacher] No speech — restarting listening');
      // No speech detected — keep listening for the same verse
      await MemorizationService.stopListening();
      if (mounted && _isTeacherMode) {
        setState(() => _teacherListening = false);
        _teacherStartListening();
      }
      return;
    }

    _teacherEvaluating = true;
    await MemorizationService.stopListening();
    if (!mounted) return;

    setState(() {
      _teacherListening = false;
      _teacherEvaluating = true;
    });

    final verse = verses![_teacherVerseIndex];
    // Same verification as tasme3 guided mode: the user must recite the
    // full verse — a partial attempt is incorrect, and the score must
    // reach the same threshold.
    final heardWords = MemorizationService.normalizeAndSplitWords(heard);
    final verseWords =
        MemorizationService.normalizeAndSplitWords(verse.textUthmani);
    final heardEnough = heardWords.length >= verseWords.length;
    final take = heardWords.isEmpty
        ? 0
        : (verseWords.length + 6).clamp(1, heardWords.length);
    final spokenSlice = take == 0 ? '' : heardWords.sublist(0, take).join(' ');
    final score =
        MemorizationService.calculateSimilarity(verse.textUthmani, spokenSlice);
    final isCorrect = score >= 65.0 && heardEnough;
    print('[Teacher] Verse ${_teacherVerseIndex + 1} score: $score '
        'heardWords=${heardWords.length}/${verseWords.length} '
        '(${isCorrect ? 'CORRECT' : 'WRONG'})');

    await Future.delayed(const Duration(milliseconds: 300));

    if (!mounted || !_isTeacherMode) return;

    setState(() {
      _teacherEvaluating = false;
      if (isCorrect) {
        _teacherLastRecitedIndex = _teacherVerseIndex;
        _teacherLastVerseIndex = _teacherVerseIndex + 1;
        _teacherVerseIndex += 1;
        // Recited verse revealed; next verse stays visible during
        // the teacher's playback, then hides on completion.
        _teacherVerseHidden = false;
        _teacherVerseAnimStart = null;
        _saveTeacherPosition();
      }
    });

    if (isCorrect) {
      print('[Teacher] Advancing to verse ${_teacherVerseIndex + 2}');
      _teacherShowResultFeedback('correct');
      if (_teacherVerseIndex >= verses!.length) {
        await _stopTeacherMode();
        if (mounted) _showTeacherCompletionDialog();
        return;
      }
      _navigateMemorizationToVersePage(_teacherVerseIndex);
      await _teacherPlayCurrentVerse();
    } else {
      _teacherShowResultFeedback('wrong');
      // Reveal the verse while the teacher repeats it — it hides again
      // when the replay finishes (onPlayerComplete).
      _setTeacherVerseHidden(false);
      await _teacherPlayCurrentVerse();
    }
  }

  void _teacherShowResultFeedback(String kind) {
    _teacherResultTimer?.cancel();
    setState(() => _teacherFeedback = kind);
    _teacherResultTimer =
        Timer(Duration(milliseconds: kind == 'correct' ? 1200 : 2200), () {
      if (mounted && _isTeacherMode) {
        setState(() => _teacherFeedback = null);
      }
    });
  }

  Future<void> _stopTeacherMode() async {
    print('[Teacher] Stopping teacher mode');
    _teacherSilenceTimer?.cancel();
    _teacherRetryTimer?.cancel();
    _teacherResultTimer?.cancel();
    await MemorizationService.stopListening();
    await _teacherAudioPlayer.stop();
    _stopWaveformAnimation();
    await MemorizationService.unmuteSystemBeep();
    if (mounted) {
      setState(() {
        _isTeacherMode = false;
        _teacherListening = false;
        _teacherAwaitingAudio = false;
        _teacherEvaluating = false;
        _teacherHeardText = '';
        _teacherFeedback = null;
        _teacherVerseHidden = false;
        _teacherVerseAnimStart = null;
      });
    }
  }

  void _showTeacherCompletionDialog() {
    final isEnglish = Globals.languageState!;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: 240),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _primaryColor,
                  _primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.workspace_premium,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEnglish ? 'Surah Completed!' : 'تم إتمام السورة!',
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isEnglish
                        ? 'You recited the whole Surah with the teacher.'
                        : 'لقد ردّدت السورة كاملة مع المعلم.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: _primaryColor,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.pop(dialogContext),
                      child: Text(
                        isEnglish ? 'Done' : 'تم',
                        style: GoogleFonts.getFont(
                          fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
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

  // Alpha for the current teacher-mode verse: hidden while the user must
  // recite, revealed when the recitation is correct or being repeated.
  double _teacherVerseAlpha(int verseIndex) {
    if (!_isTeacherMode || verseIndex != _teacherVerseIndex) return 1.0;
    final start = _teacherVerseAnimStart;
    if (start == null) return _teacherVerseHidden ? 0.0 : 1.0;
    final t = (DateTime.now().difference(start).inMilliseconds /
            _memorizationFadeDuration.inMilliseconds)
        .clamp(0.0, 1.0);
    return _teacherVerseHidden ? 1.0 - t : t;
  }

  void _setTeacherVerseHidden(bool hidden) {
    if (_teacherVerseHidden == hidden) return;
    setState(() {
      _teacherVerseHidden = hidden;
      _teacherVerseAnimStart = DateTime.now();
    });
    _ensureFadeTimer();
  }

  Widget _buildTeacherStatusBanner() {
    final isEnglish = Globals.languageState!;
    final verseNumber = (_teacherVerseIndex + 1).clamp(1, verses?.length ?? 1);
    final arNum = _toArabicNumber(verseNumber, false);

    String text;
    Color color;
    IconData icon;

    if (_teacherFeedback == 'correct') {
      text = isEnglish ? 'Well done!' : 'أحسنت!';
      color = Colors.green.shade700;
      icon = Icons.check_circle;
    } else if (_teacherFeedback == 'wrong') {
      text = isEnglish
          ? 'Not quite — listen to the teacher again'
          : 'ليست صحيحة — استمع إلى المعلم';
      color = Colors.red;
      icon = Icons.replay;
    } else if (_teacherEvaluating) {
      text = isEnglish
          ? 'Checking your recitation...'
          : 'جاري التحقق من تلاوتك...';
      color = Colors.orange;
      icon = Icons.hourglass_top;
    } else if (_teacherAwaitingAudio) {
      text = isEnglish ? 'Listen to the teacher...' : 'استمع إلى المعلم...';
      color = _primaryColor;
      icon = Icons.record_voice_over;
    } else if (_teacherListening) {
      text = isEnglish
          ? 'Now you — recite verse $verseNumber'
          : 'الآن دورك — ردّد الآية $arNum';
      color = Colors.green.shade700;
      icon = Icons.mic;
    } else {
      text = isEnglish
          ? 'Quran Teacher — verse $verseNumber'
          : 'مصحف المعلم — الآية $arNum';
      color = _primaryColor;
      icon = Icons.school;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.35), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: GoogleFonts.getFont(
                fontFamily,
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showPermissionDialog() {
    final isEnglish = Globals.languageState!;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEnglish ? 'Microphone Permission' : 'إذن الميكروفون'),
        content: Text(
          isEnglish
              ? 'Microphone permission is required for memorization feature.'
              : 'إذن الميكروفون مطلوب لميزة التسميع.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isEnglish ? 'Cancel' : 'إلغاء'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: Text(isEnglish ? 'Settings' : 'الإعدادات'),
          ),
        ],
      ),
    );
  }

  void _showMemorizationErrorDialog() {
    final isEnglish = Globals.languageState!;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEnglish ? 'Error' : 'خطأ'),
        content: Text(
          isEnglish
              ? 'Speech recognition is not available on this device.'
              : 'التعرف على الصوت غير متاح على هذا الجهاز.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isEnglish ? 'OK' : 'حسناً'),
          ),
        ],
      ),
    );
  }

  void _showCompletionDialog() {
    final isEnglish = Globals.languageState!;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: 280),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryColor,
                  primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                // Decorative pattern
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15,
                  left: -15,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),

                // Main content
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with icon and title
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.celebration,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              isEnglish
                                  ? 'Memorization Complete!'
                                  : 'اكتمل التسميع!',
                              style: GoogleFonts.getFont(
                                fontFamily,
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 4,
                                    offset: const Offset(1, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 20),

                      // Message content
                      Text(
                        _incorrectVerseIndices.isEmpty
                            ? (isEnglish
                                ? 'You have recited all verses. Great job!'
                                : 'لقد سمّعت جميع الآيات. أحسنت!')
                            : (isEnglish
                                ? 'Completed! Correct: ${_memorizedVerseIndices.length}, Incorrect: ${_incorrectVerseIndices.length}'
                                : 'انتهى التسميع! صحيح: ${_toArabicNumber(_memorizedVerseIndices.length, false)}، غير صحيح: ${_toArabicNumber(_incorrectVerseIndices.length, false)}'),
                        style: GoogleFonts.getFont(
                          fontFamily,
                          color: Colors.white,
                          fontSize: 16,
                          height: 1.6,
                          fontWeight: FontWeight.w500,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 2,
                              offset: const Offset(1, 1),
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),

                      // Action button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(
                            isEnglish ? 'OK' : 'حسناً',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Auto-dismiss indicator
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  )
                      .animate(onPlay: (controller) => controller.repeat())
                      .scaleXY(
                          begin: 1.0,
                          end: 0.3,
                          duration: 2000.ms,
                          curve: Curves.easeInOut)
                      .then()
                      .scaleXY(
                          begin: 0.3,
                          end: 1.0,
                          duration: 2000.ms,
                          curve: Curves.easeInOut),
                ),
              ],
            ),
          )
              .animate()
              .slideY(
                  begin: 1.0,
                  end: 0.0,
                  duration: 500.ms,
                  curve: Curves.elasticOut)
              .fadeIn(duration: 500.ms),
        );
      },
    );
  }

  // Removed old dialog methods - no longer using dialogs for memorization

  Future<void> _showMemorizationInfoDialog() async {
    final isEnglish = Globals.languageState!;
    final prefs = await SharedPreferences.getInstance();
    final hasShown = prefs.getBool(_memorizationInfoShownKey) ?? false;

    if (hasShown) return;

    await prefs.setBool(_memorizationInfoShownKey, true);

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: 380),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryColor,
                  primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                // Decorative pattern
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15,
                  left: -15,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),

                // Main content
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with icon and title
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.record_voice_over,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              isEnglish ? 'Memorization Mode' : 'وضع التسميع',
                              style: GoogleFonts.getFont(
                                fontFamily,
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 4,
                                    offset: const Offset(1, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 20),

                      // Instructions content
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildInfoRow(
                            icon: Icons.visibility_off,
                            text: isEnglish
                                ? 'All verses will be hidden'
                                : 'جميع الآيات ستختفي',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.mic,
                            text: isEnglish
                                ? 'Recite verses continuously aloud'
                                : 'اقرأ الآيات متواصلة بصوت عالٍ',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.check_circle,
                            text: isEnglish
                                ? 'Correct verses will appear'
                                : 'الآيات الصحيحة ستظهر',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.error_outline,
                            text: isEnglish
                                ? 'Wrong verses are marked in red while moving to the next'
                                : 'الآيات الخاطئة تُعلَّم بالأحمر مع الاستمرار للتالية',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.save,
                            text: isEnglish
                                ? 'Progress is saved automatically when you stop'
                                : 'يتم حفظ تقدمك تلقائياً عند الإيقاف',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.history,
                            text: isEnglish
                                ? 'Tap the mic to resume, long press to see options'
                                : 'اضغط على الميك للاستئناف، اضغط مطولاً لعرض الخيارات',
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 16),

                      // Internet warning section
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.wifi,
                              color: Colors.orange,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isEnglish
                                    ? 'Arabic speech recognition requires internet connection'
                                    : 'التعرف الصوتي العربي يحتاج اتصال إنترنت',
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Action button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(
                            isEnglish ? 'Got it!' : 'فهمت!',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Auto-dismiss indicator
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  )
                      .animate(onPlay: (controller) => controller.repeat())
                      .scaleXY(
                          begin: 1.0,
                          end: 0.3,
                          duration: 2000.ms,
                          curve: Curves.easeInOut)
                      .then()
                      .scaleXY(
                          begin: 0.3,
                          end: 1.0,
                          duration: 2000.ms,
                          curve: Curves.easeInOut),
                ),
              ],
            ),
          )
              .animate()
              .slideY(
                  begin: 1.0,
                  end: 0.0,
                  duration: 500.ms,
                  curve: Curves.elasticOut)
              .fadeIn(duration: 500.ms),
        );
      },
    );
  }

  Future<void> _showTeacherInfoDialog() async {
    final isEnglish = Globals.languageState!;
    final prefs = await SharedPreferences.getInstance();
    final hasShown = prefs.getBool(_teacherInfoShownKey) ?? false;

    if (hasShown) return;

    await prefs.setBool(_teacherInfoShownKey, true);

    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: 380),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryColor,
                  primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15,
                  left: -15,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.school,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              isEnglish ? 'Quran Teacher' : 'مصحف المعلم',
                              style: GoogleFonts.getFont(
                                fontFamily,
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 4,
                                    offset: const Offset(1, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 20),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildInfoRow(
                            icon: Icons.record_voice_over,
                            text: isEnglish
                                ? 'The teacher recites each verse aloud'
                                : 'المعلم يقرأ كل آية بصوت عالٍ',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.visibility_off,
                            text: isEnglish
                                ? 'The verse hides when the teacher finishes'
                                : 'تختفي الآية بعد ما ينتهي المعلم',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.mic,
                            text: isEnglish
                                ? 'Recite the full verse back — partial recitation does not count'
                                : 'ردّد الآية كاملة — التسميع الناقص لا يُحتسب',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.check_circle,
                            text: isEnglish
                                ? 'Correct → the verse appears and the next one plays'
                                : 'الصحيحة تظهر وتنتقل للآية التالية',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.replay,
                            text: isEnglish
                                ? 'Wrong → the verse shows while the teacher repeats it'
                                : 'الخاطئة تظهر والمعلم يعيدها',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.save,
                            text: isEnglish
                                ? 'Progress is saved automatically — you can resume later'
                                : 'يتم حفظ تقدمك تلقائياً — يمكنك الاستئناف لاحقاً',
                          ),
                          const SizedBox(height: 12),
                          _buildInfoRow(
                            icon: Icons.history,
                            text: isEnglish
                                ? 'You can start from any verse using the verse menu'
                                : 'يمكنك البدء من أي آية باستخدام قائمة الآيات',
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Colors.orange.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.wifi,
                              color: Colors.orange,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isEnglish
                                    ? 'Verse audio and Arabic speech recognition require internet'
                                    : 'صوت الآيات والتعرف الصوتي العربي يحتاجان إنترنت',
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text(
                            isEnglish ? 'Got it!' : 'فهمت!',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
              .animate()
              .slideY(
                  begin: 1.0,
                  end: 0.0,
                  duration: 500.ms,
                  curve: Curves.elasticOut)
              .fadeIn(duration: 500.ms),
        );
      },
    );
  }

  Future<void> _showMemorizationResumeDialog() async {
    final isEnglish = Globals.languageState!;

    // Load latest saved position (fields may not be loaded if memorization never started)
    await _loadMemorizationPosition();

    final resumeIndex = _lastMemorizationVerseIndex;
    final lastRecitedIndex = _lastRecitedVerseIndex;
    final hasResume = resumeIndex != null && resumeIndex > 0;
    final hasRecited = lastRecitedIndex != null && lastRecitedIndex >= 0;

    if (!hasResume && !hasRecited) {
      _showPrimarySnackBar(
          isEnglish ? 'No saved progress' : 'لا يوجد تقدم محفوظ');
      return;
    }

    String verseTextAt(int index) {
      if (verses == null || index < 0 || index >= verses!.length) return '';
      return verses![index].textUthmani;
    }

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(minHeight: 280),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primaryColor,
                  primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                // Decorative pattern
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15,
                  left: -15,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),

                // Main content
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with icon and title
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.history,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              isEnglish
                                  ? 'Resume Memorization'
                                  : 'استئناف التسميع',
                              style: GoogleFonts.getFont(
                                fontFamily,
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 4,
                                    offset: const Offset(1, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 20),

                      // Last recited verse (already revealed, safe to show text)
                      if (hasRecited) ...[
                        _buildResumeVerseBox(
                          isEnglish: isEnglish,
                          label: isEnglish
                              ? 'Last verse you recited:'
                              : 'آخر آية سمعتها:',
                          verseNumber: lastRecitedIndex! + 1,
                          verseText: verseTextAt(lastRecitedIndex!),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Next verse to recite - number only so it isn't spoiled
                      if (hasResume) ...[
                        _buildResumeVerseBox(
                          isEnglish: isEnglish,
                          label: isEnglish
                              ? 'You will resume from:'
                              : 'هتكمّل التسميع من:',
                          verseNumber: resumeIndex! + 1,
                          verseText: '',
                          isNextVerse: true,
                        ),
                      ],
                      const SizedBox(height: 24),

                      // Resume button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                            _startMemorizationModeInternal(
                                null); // Resume from saved position
                          },
                          child: Text(
                            isEnglish ? 'Resume' : 'استئناف',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Restart button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () async {
                            Navigator.pop(dialogContext);
                            // Clear saved position and start from beginning
                            _lastMemorizationVerseIndex = null;
                            _lastRecitedVerseIndex = null;
                            _memorizationStartIndex = 0;
                            await _saveMemorizationPosition();
                            _startMemorizationModeInternal(0);
                          },
                          child: Text(
                            isEnglish
                                ? 'Restart from Beginning'
                                : 'إعادة من البداية',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white.withOpacity(0.8),
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
              .animate()
              .slideY(
                  begin: 1.0,
                  end: 0.0,
                  duration: 500.ms,
                  curve: Curves.elasticOut)
              .fadeIn(duration: 500.ms),
        );
      },
    );
  }

  Widget _buildInfoRow({required IconData icon, required String text}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.getFont(
              fontFamily,
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResumeVerseBox({
    required bool isEnglish,
    required String label,
    required int verseNumber,
    required String verseText,
    bool isNextVerse = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isNextVerse
            ? Colors.white.withOpacity(0.18)
            : Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.getFont(
              fontFamily,
              color: Colors.white.withOpacity(0.8),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'آية $verseNumber',
            style: GoogleFonts.getFont(
              fontFamily,
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (verseText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              verseText,
              style: GoogleFonts.getFont(
                fontFamily,
                color: Colors.white.withOpacity(0.9),
                fontSize: 14,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _saveReadingPosition();
    _audioPlayer.dispose();
    _hideMediaNotification();
    _pageController.dispose();
    for (final controller in _pageScrollControllers.values) {
      controller.dispose();
    }
    _searchController.dispose();
    _stopAutoScroll(); // Stop auto-scroll timer
    MemorizationService.stopListening(); // Stop speech recognition
    MemorizationService.unmuteSystemBeep();
    MemorizationService.onStatusChanged = null;
    MemorizationService.onErrorOccurred = null;
    MemorizationService.onSoundLevelChanged = null;
    _silenceTimer?.cancel(); // Cancel silence timer
    _resultDisplayTimer?.cancel(); // Cancel result display timer
    _restartDebounceTimer?.cancel(); // Cancel restart debounce timer
    _errorBannerTimer?.cancel(); // Cancel error banner timer
    _fadeTimer?.cancel(); // Cancel verse fade animation timer
    _stopWaveformAnimation(); // Stop waveform animation
    _teacherSilenceTimer?.cancel();
    _teacherRetryTimer?.cancel();
    _teacherAudioPlayer.dispose();
    Globals.isSearching = false;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _saveReadingPosition();
      Globals.isSearching = false;
    } else if (state == AppLifecycleState.resumed) {
      _loadReadingPosition();
      Globals.isSearching = false;
    }
  }

  // Add WillPopCallback to handle device back button
  Future<bool> _onWillPop() async {
    await _saveReadingPosition();
    setState(() {
      _isFabMenuOpen = false;
    });
    return true; // Allow the back navigation
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text;
      _filterVerses();
      if (_searchQuery.isEmpty) {
        print('🔍 DEBUG: Search cancelled - restoring to page $_savedLastPage');
        _currentPage = _savedLastPage;
      } else {
        _currentPage = 0;
      }
    });

    if (_searchQuery.isEmpty) {
      _loadScrollOffsetForPage(_currentPage).then((value) {
        _pendingRestoreOffset = value;
        _restoreScrollForCurrentPage();
      });
    } else {
      _pendingRestoreOffset = 0.0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncPageControllerToCurrentPage();
      });
    }

    // Check for juz verses after search/filter
    _checkAndShowJuzDialog();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPageControllerToCurrentPage();
    });
  }

  String _normalizeArabic(String input) {
    final diacritics = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]');
    String normalized = input.replaceAll(diacritics, '');

    // Unify letter variations
    normalized = normalized.replaceAll(RegExp(r'[إأٱآ]'), 'ا');
    normalized = normalized.replaceAll('ى', 'ي');
    normalized = normalized.replaceAll('ؤ', 'و');
    normalized = normalized.replaceAll('ئ', 'ي');
    normalized = normalized.replaceAll('ـ', ''); // Tatweel

    return normalized;
  }

  void _filterVerses() {
    final query = _normalizeArabic(_searchQuery);

    if (query.isEmpty) {
      filteredVerses = verses;
    } else {
      filteredVerses = verses?.where((verse) {
        final verseText = _normalizeArabic(verse.textUthmani);
        return verseText.contains(query);
      }).toList();
    }
  }

  Future<void> _loadLastPage() async {
    // DEBUG: Log load attempt
    print(
        '📄 DEBUG: _loadLastPage called - _shouldSavePosition: $_shouldSavePosition');
    print('📄 DEBUG: _isKhatmaSession: $_isKhatmaSession');

    // Only load saved page if we should save position (not from daily ayah)
    if (!_shouldSavePosition) {
      print(
          '📄 DEBUG: Skipping saved page load - _shouldSavePosition is false');
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    int savedPage;

    if (_isKhatmaSession) {
      // Load khatma-specific page
      final gen = prefs.getInt('khatma_gen') ?? 0;
      savedPage =
          prefs.getInt('khatma_${gen}_surah_${widget.surahId}_page') ?? 0;
      print('📄 DEBUG: Loaded khatma page: $savedPage (gen: $gen)');
    } else {
      // Load manual bookmark page
      savedPage = prefs.getInt('manual_last_page_${widget.surahId}') ?? 0;
      print('📄 DEBUG: Loaded manual page: $savedPage');
    }

    if (!mounted) return;
    setState(() {
      _savedLastPage = savedPage;
      if (_searchQuery.isEmpty) {
        _currentPage = savedPage.clamp(0, _maxPageIndexForCurrentList());
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncPageControllerToCurrentPage();
    });
    print(
        '📄 DEBUG: Final saved page: $savedPage, current page: $_currentPage');
  }

  Future<void> _saveLastPage() async {
    // Only save if this session allows it AND we're not searching
    if (!_allowPositionSaving || _searchQuery.isNotEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    if (_isKhatmaSession) {
      final gen = prefs.getInt('khatma_gen') ?? 0;
      await prefs.setInt(
          'khatma_${gen}_surah_${widget.surahId}_page', _currentPage);
      await prefs.setInt('khatma_${gen}_last_surah', widget.surahId);
      await prefs.setInt('khatma_${gen}_last_page', _currentPage);
    } else {
      await prefs.setInt('last_page_${widget.surahId}', _currentPage);
    }
    _savedLastPage = _currentPage;
  }

  String _scrollOffsetKeyForPage(int page) {
    return 'scroll_offset_${widget.surahId}_$page';
  }

  Future<double> _loadScrollOffsetForPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    if (_isKhatmaSession) {
      final gen = prefs.getInt('khatma_gen') ?? 0;
      return prefs.getDouble('khatma_${gen}_surah_${widget.surahId}_offset') ??
          0.0;
    } else {
      // Load manual bookmark offset
      return prefs.getDouble('manual_last_offset_${widget.surahId}') ??
          prefs.getDouble(_scrollOffsetKeyForPage(page)) ??
          0.0;
    }
  }

  Future<void> _saveScrollOffsetForPage(int page) async {
    // Only save if this session allows it AND we're not searching
    if (!_allowPositionSaving || _searchQuery.isNotEmpty) return;
    final controller = _pageScrollControllers[page];
    if (controller == null || !controller.hasClients) return;

    final prefs = await SharedPreferences.getInstance();
    if (_isKhatmaSession) {
      final gen = prefs.getInt('khatma_gen') ?? 0;
      await prefs.setDouble(
          'khatma_${gen}_surah_${widget.surahId}_offset', controller.offset);
      await prefs.setInt('khatma_${gen}_last_surah', widget.surahId);
      await prefs.setInt('khatma_${gen}_last_page', _currentPage);
      await prefs.setDouble('khatma_${gen}_last_offset', controller.offset);
    } else {
      await prefs.setDouble(_scrollOffsetKeyForPage(page), controller.offset);
    }
  }

  Future<void> _saveManualBookmark() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Save manual bookmark position (separate from khatma)
      await prefs.setInt('manual_last_page_${widget.surahId}', _currentPage);
      await prefs.setInt('manual_last_surah', widget.surahId);

      // Save scroll offset for the current page
      final controller = _pageScrollControllers[_currentPage];
      if (controller != null && controller.hasClients) {
        await prefs.setDouble(
            'manual_last_offset_${widget.surahId}', controller.offset);
      }

      // Update UI to show bookmark as filled
      if (mounted) {
        setState(() {});
      }

      // Show success message
      _showPrimarySnackBar(isEnglish ? 'Bookmark saved' : 'تم حفظ الصفحة');
    } catch (e) {
      print('Error saving manual bookmark: $e');
      if (mounted) {
        _showPrimarySnackBar(
            isEnglish ? 'Failed to save bookmark' : 'فشل حفظ الصفحة');
      }
    }
  }

  // Check if current page is bookmarked
  Future<bool> _isCurrentPageBookmarked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPage =
          prefs.getInt('manual_last_page_${widget.surahId}') ?? -1;
      return savedPage == _currentPage;
    } catch (e) {
      return false;
    }
  }

  Future<void> _saveReadingPosition() async {
    print('💾 DEBUG: _saveReadingPosition called');
    print('💾 DEBUG: _allowPositionSaving: $_allowPositionSaving');

    // Only save position if this session allows saving
    if (!_allowPositionSaving) {
      print(
          '💾 DEBUG: Position saving blocked - _allowPositionSaving is false');
      return;
    }

    if (_searchQuery.isNotEmpty) {
      print('💾 DEBUG: Position saving blocked - search is active');
      return;
    }

    print('💾 DEBUG: Saving position - page $_currentPage');
    await _saveLastPage();
    await _saveScrollOffsetForPage(_currentPage);
    print('💾 DEBUG: Position saved successfully');
  }

  Future<void> _loadReadingPosition() async {
    // DEBUG: Log load attempt
    print('📂 DEBUG: _loadReadingPosition called');
    print('📂 DEBUG: _shouldSavePosition: $_shouldSavePosition');

    // Only load if we are supposed to save position (i.e., from surah_list)
    if (!_shouldSavePosition) {
      print('📂 DEBUG: Skipping saved position load');
      return;
    }

    await _loadLastPage();
    if (_isKhatmaSession) {
      _pendingRestoreOffset = await _loadScrollOffsetForPage(_currentPage);
    } else {
      _pendingRestoreOffset = await _loadScrollOffsetForPage(_currentPage);
    }
    print(
        '📂 DEBUG: Loaded last page: $_currentPage, offset: $_pendingRestoreOffset');
    _restoreScrollForCurrentPage();
  }

  void _restoreScrollForCurrentPage() {
    // DEBUG: Log restoration attempt
    print('🔄 DEBUG: _restoreScrollForCurrentPage called');
    print('🔄 DEBUG: widget.targetVerseNumber: ${widget.targetVerseNumber}');
    print('🔄 DEBUG: _shouldSavePosition: $_shouldSavePosition');

    // Skip scroll restoration if we have a target verse to scroll to
    // OR if we shouldn't save/restore position (daily ayah case)
    if (widget.targetVerseNumber != null || !_shouldSavePosition) {
      print(
          '🔄 DEBUG: Restoration blocked - targetVerseNumber: ${widget.targetVerseNumber}, shouldSave: $_shouldSavePosition');
      return;
    }

    print('🔄 DEBUG: Restoring scroll position');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = _pageScrollControllers[_currentPage];
      if (controller == null || !controller.hasClients) return;

      final max = controller.position.maxScrollExtent;
      final target = _pendingRestoreOffset.clamp(0.0, max);
      print('🔄 DEBUG: Jumping to offset: $target (max: $max)');
      if (_isFirstTimeOpen) {
        _isFirstTimeOpen = false;
        controller.jumpTo(target);
      }
    });
  }

  void _setupAudioListeners() {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted && !_isDisposed) {
        setState(() {
          _playerState = state;
          _isPlaying = state == PlayerState.playing;
          _showAudioControls = _isPlaying;
          _isPlayButtonLoading = false;
        });

        // Handle media notification based on player state
        if (state == PlayerState.playing) {
          _showMediaNotification();
        } else {
          _hideMediaNotification();
        }
      }
    });

    _audioPlayer.onDurationChanged.listen((duration) {
      if (mounted) setState(() => _duration = duration);
      // Update notification when duration is available
      if (_isPlaying && mounted) {
        _updateMediaNotification();
      }
    });

    _audioPlayer.onPositionChanged.listen((position) {
      if (mounted) setState(() => _position = position);
      // Update notification progress during playback
      if (_isPlaying && mounted) {
        _updateMediaNotification();
      }
    });

    _audioPlayer.onPlayerComplete.listen((event) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
          _showAudioControls = false;
          _isPlayButtonLoading = false;
          // Keep verse highlighted - don't clear _selectedVerse
        });
        _hideMediaNotification();
      }
    });
  }

  Future<void> _initialize() async {
    await _loadAllChapters();
    await _loadVerses();
    if (!widget.startAtLastPage) {
      await _loadReadingPosition();
    }
    await _checkScrollInstruction();
  }

  Future<void> _checkScrollInstruction() async {
    final prefs = await SharedPreferences.getInstance();
    final globalKey = 'scroll_instruction_shown_globally';
    final hasShown = prefs.getBool(globalKey) ?? false;

    final maxPage = _maxPageIndexForCurrentList();
    final hasPagination = maxPage > 0;

    if (hasPagination && !hasShown) {
      setState(() {
        _showScrollInstruction = true;
      });

      // Mark as shown globally for the entire app
      await prefs.setBool(globalKey, true);

      // Removed auto-hide - message now stays until user clicks a button
    }
  }

  Future<void> _loadVerses() async {
    try {
      final quranData = await QuranServices.loadLocalVerses(widget.surahId);
      if (!mounted) return;

      verses = quranData.verses;
      filteredVerses = verses;
      _allVersesText = _combineVersesWithIcons(verses!);

      await _buildMushafPages();
      if (!mounted) return;

      final maxPage = _maxPageIndexForCurrentList();
      final initialRealPage =
          (widget.startAtLastPage && widget.targetVerseNumber == null)
              ? maxPage
              : _currentPage.clamp(0, maxPage);

      _pageController.dispose();
      _pageController = PageController(
        initialPage: _pageViewIndexForRealPage(initialRealPage),
      );

      setState(() {
        isLoading = false;
        _currentPage = initialRealPage;
        if (widget.startAtLastPage && widget.targetVerseNumber == null) {
          _savedLastPage = initialRealPage;
        }
      });

      if (widget.startAtLastPage &&
          widget.targetVerseNumber == null &&
          _allowPositionSaving) {
        await _saveLastPage();
      }

      // Only restore scroll position if we don't have a target verse AND we should save position
      if (_searchQuery.isEmpty &&
          widget.targetVerseNumber == null &&
          _shouldSavePosition &&
          !widget.startAtLastPage) {
        print(
            '📖 DEBUG: Restoring position on load - _shouldSavePosition: $_shouldSavePosition');
        _pendingRestoreOffset = await _loadScrollOffsetForPage(_currentPage);
        _restoreScrollForCurrentPage();
      } else {
        print(
            '📖 DEBUG: Skipping position restoration - searchQuery: "${_searchQuery}", targetVerse: ${widget.targetVerseNumber}, shouldSave: $_shouldSavePosition');
      }

      // Scroll to target verse if specified
      if (widget.targetVerseNumber != null && verses != null) {
        print(
            '📖 DEBUG: Scrolling to target verse: ${widget.targetVerseNumber}');
        _scrollToVerse(widget.targetVerseNumber!);
      }

      // Check for juz verses on initial load
      _checkAndShowJuzDialog();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncPageControllerToCurrentPage();
      });
    } catch (e) {
      setState(() {
        errorMessage =
            isEnglish ? 'Error loading verses' : 'حدث خطأ في تحميل الآيات';
        isLoading = false;
      });
    }
  }

  // Scroll to specific verse
  void _scrollToVerse(int verseNumber) {
    // DEBUG: Log scroll attempt
    print('🎯 DEBUG: _scrollToVerse called with verseNumber: $verseNumber');
    print('🎯 DEBUG: Current _shouldSavePosition: $_shouldSavePosition');

    if (verses == null || verseNumber < 1 || verseNumber > verses!.length)
      return;

    int targetPage;
    if (_searchQuery.isNotEmpty) {
      // Search mode uses legacy fixed-size pagination
      targetPage = ((verseNumber - 1) ~/ _pageSize)
          .clamp(0, _maxPageIndexForCurrentList());
    } else {
      // Mushaf mode: find the mushaf page that contains this verse number
      int found = 0;
      for (int i = 0; i < _mushafPages.length; i++) {
        final pageVerses = _mushafPages[i];
        if (pageVerses.isEmpty) continue;

        final startAyah = verses!.indexOf(pageVerses.first) + 1;
        final endAyah = verses!.indexOf(pageVerses.last) + 1;
        if (verseNumber >= startAyah && verseNumber <= endAyah) {
          found = i;
          break;
        }
      }
      targetPage = found.clamp(0, _maxPageIndexForCurrentList());
    }

    print(
        '🎯 DEBUG: Calculated targetPage: $targetPage (from page $_currentPage)');

    // Set current page to target page
    setState(() {
      _currentPage = targetPage;
    });

    print('🎯 DEBUG: _currentPage changed to: $_currentPage');

    // Wait for page to be ready then scroll
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      // Navigate to target page
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_pageViewIndexForRealPage(targetPage));

        // After page change, scroll to verse within page
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final controller = _scrollControllerForPage(targetPage);
          if (controller.hasClients) {
            // Get actual verse items for this page to calculate precise position
            final pageVerses = _pageItemsForIndex(targetPage);
            final actualVerseIndexInPage = pageVerses.indexWhere(
                (verse) => verses!.indexOf(verse) + 1 == verseNumber);

            // Use more accurate height calculation based on actual verse content
            final estimatedVerseHeight =
                80.0; // More realistic height per verse with spacing
            final targetOffset =
                (actualVerseIndexInPage >= 0 ? actualVerseIndexInPage : 0) *
                    estimatedVerseHeight;

            // Small delay to ensure page is rendered
            Future.delayed(const Duration(milliseconds: 150), () {
              if (mounted && controller.hasClients) {
                // Check if we can scroll to the target position
                final maxScroll = controller.position.maxScrollExtent;
                final finalTargetOffset = targetOffset.clamp(0.0, maxScroll);

                controller.animateTo(
                  finalTargetOffset,
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeInOut,
                );

                // Highlight the target verse
                setState(() {
                  _selectedVerse = verseNumber;
                });

                print(
                    '🎯 DEBUG: Scrolled to verse $verseNumber on page $targetPage');
              }
            });
          }
        });
      }
    });
  }

  int _maxPageIndexForCurrentList() {
    if (_searchQuery.isNotEmpty) {
      final list = filteredVerses ?? verses ?? <Verse>[];
      if (list.isEmpty) return 0;
      return (list.length - 1) ~/ _pageSize;
    }

    if (_mushafPages.isEmpty) return 0;
    return _mushafPages.length - 1;
  }

  void _checkAndShowJuzDialog() {
    final currentPageVerses = _pageItemsForIndex(_currentPage);

    // Check if any verse on the current page has a juz field
    for (final verse in currentPageVerses) {
      if (verse.juz != null) {
        setState(() {
          _currentJuzNumber = verse.juz;
          _isJuzDialogVisible = true;
        });

        // Auto-hide the dialog after 2 seconds
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            setState(() {
              _isJuzDialogVisible = false;
            });
          }
        });

        break; // Only show once per page
      }
    }
  }

  List<Verse> _pageItemsForIndex(int pageIndex) {
    if (_searchQuery.isNotEmpty) {
      final list = filteredVerses ?? verses ?? <Verse>[];
      if (list.isEmpty) return <Verse>[];
      final start = (pageIndex * _pageSize).clamp(0, list.length);
      final end = (start + _pageSize).clamp(0, list.length);
      return list.sublist(start, end);
    }

    if (_mushafPages.isEmpty) return <Verse>[];
    if (pageIndex < 0 || pageIndex >= _mushafPages.length) return <Verse>[];
    return _mushafPages[pageIndex];
  }

  String _toArabicNumber(int number, bool withIcon) {
    final arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

    final arabicNumber = number.toString().split('').map((d) {
      return arabicDigits[int.parse(d)];
    }).join();

    return withIcon ? '۝$arabicNumber' : arabicNumber;
  }

  String _combineVersesWithIcons(List<Verse> verses) {
    final buffer = StringBuffer();
    for (int i = 0; i < verses.length; i++) {
      final verse = verses[i];
      final verseNumber = i + 1;
      final verseIcon = _toArabicNumber(verseNumber, true);

      buffer.write(verse.textUthmani);
      buffer.write(' $verseIcon');

      if (i < verses.length - 1) {
        buffer.write(' ');
      }
    }
    return buffer.toString();
  }

  Future<void> _openSurahAudioPlayer({
    int? initialVerseNumber,
    String? pickerTitle,
  }) async {
    try {
      if (_isTeacherMode) unawaited(_stopTeacherMode());
      if (verses == null || verses!.isEmpty) return;

      setState(() => _isPlayButtonLoading = true);

      final readerKey = await _pickVerseReaderKey(title: pickerTitle);
      if (readerKey == null || !mounted) {
        if (mounted) setState(() => _isPlayButtonLoading = false);
        return;
      }

      await _audioPlayer.stop();
      final firstGlobalVerseNumber =
          await _getGlobalVerseNumber(widget.surahId, 1);
      if (!mounted) return;

      final reader = _audioReaders.firstWhere(
        (r) => r['key'] == readerKey,
        orElse: () => _audioReaders[0],
      );

      setState(() {
        _isPlaying = false;
        _showAudioControls = false;
        _isPlayButtonLoading = false;
      });

      await Navigator.push<int>(
        context,
        MaterialPageRoute(
          builder: (context) => SurahAudioPlayerPage(
            surahId: widget.surahId,
            surahName: widget.surahName,
            arabicName: widget.arabicName,
            verses: verses!,
            readerKey: readerKey,
            readerNameAr: reader['ar'] ?? '',
            readerNameEn: reader['en'] ?? '',
            edition: _editionForReader(readerKey),
            bitrate: _bitrateForReader(readerKey),
            firstGlobalVerseNumber: firstGlobalVerseNumber,
            initialVerseNumber: initialVerseNumber,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isPlayButtonLoading = false);
        _showPrimarySnackBar(
          isEnglish
              ? 'Unable to start Surah playback.'
              : 'تعذر بدء تشغيل السورة.',
        );
      }
    }
  }

  Future<void> _playSurah() async {
    await _openSurahAudioPlayer(
      pickerTitle: isEnglish ? 'Choose reciter' : 'اختر القارئ',
    );
  }

  Future<void> _pauseSurah() async {
    await _audioPlayer.pause();
    setState(() => _isPlaying = false);
  }

  Future<void> _stopSurah() async {
    await _audioPlayer.stop();
    setState(() {
      _isPlaying = false;
      _position = Duration.zero;
      _showAudioControls = false;
    });
  }

  Future<void> _cancelDownload() async {
    _downloadCancelToken
        ?.cancel(isEnglish ? 'Download cancelled' : 'تم إلغاء التنزيل');
    setState(() {
      _isDownloading = false;
      _downloadProgress = 0.0;
    });
    _showPrimarySnackBar(isEnglish ? 'Download cancelled' : 'تم إلغاء التنزيل');
  }

  Future<void> _downloadAudio() async {
    try {
      final readerKey = await _pickReaderKey();
      if (readerKey == null) return;
      if (!mounted) return;
      _downloadCancelToken = CancelToken();

      // If this reader is already downloaded, don't re-download
      final existingPath = await _getLocalPathForReader(readerKey);
      if (existingPath != null) {
        if (!mounted) return;
        setState(() {
          _isDownloading = true;
          _downloadProgress = 0.5;
        });
        await _downloadTeacherVerseAudio(
          readerKey,
          onProgress: (completed, total) {
            if (mounted) {
              setState(() {
                _downloadProgress =
                    0.5 + (total == 0 ? 0 : completed / total * 0.5);
              });
            }
          },
        );
        if (!mounted) return;
        setState(() {
          _isDownloading = false;
          _downloadProgress = 0;
          _isDownloaded = true;
          _localAudioPath = existingPath;
        });
        _showPrimarySnackBar(
          isEnglish
              ? 'Audio is ready for offline teaching'
              : 'الصوت جاهز للتعليم دون إنترنت',
        );
        return;
      }

      final dir = await getApplicationDocumentsDirectory();
      final filePath = '${dir.path}/surah_${widget.surahId}_$readerKey.mp3';
      final partFilePath = '$filePath.part';

      if (mounted) {
        setState(() {
          _isDownloading = true;
          _downloadProgress = 0.0;
        });
      }

      final dio = Dio();
      await dio.download(
        _buildSurahAudioUrl(readerKey),
        partFilePath,
        cancelToken: _downloadCancelToken,
        onReceiveProgress: (received, total) {
          if (total != -1 && mounted) {
            setState(() {
              _downloadProgress = (received / total) * 0.5;
            });
          }
        },
      );

      final downloadedSurahFile = File(partFilePath);
      if (!await downloadedSurahFile.exists() ||
          await downloadedSurahFile.length() == 0) {
        throw StateError('Downloaded empty Surah audio');
      }
      final surahFile = File(filePath);
      if (await surahFile.exists()) await surahFile.delete();
      await downloadedSurahFile.rename(filePath);

      await _downloadTeacherVerseAudio(
        readerKey,
        onProgress: (completed, total) {
          if (mounted) {
            setState(() {
              _downloadProgress =
                  0.5 + (total == 0 ? 0 : completed / total * 0.5);
            });
          }
        },
      );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_audioPrefsKey(readerKey), filePath);
      await prefs.setString(_readerPrefsKey(), readerKey);

      if (mounted) {
        setState(() {
          _isDownloading = false;
          _isDownloaded = true;
          _localAudioPath = filePath;
        });

        _showPrimarySnackBar(isEnglish
            ? 'Audio and teaching clips downloaded successfully'
            : 'تم تنزيل الصوت ومقاطع التعليم بنجاح');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _downloadProgress = 0;
        });

        if (!(_downloadCancelToken?.isCancelled ?? false)) {
          _showPrimarySnackBar(isEnglish ? 'Download failed' : 'فشل التنزيل');
        }
      }
    }
  }

  Future<void> _checkIfDownloaded() async {
    final prefs = await SharedPreferences.getInstance();

    _selectedReaderKey ??= prefs.getString(_readerPrefsKey());
    final readerKey = _selectedReaderKey;
    if (readerKey == null) return;

    final path = await _getLocalPathForReader(readerKey);
    if (!mounted) return;
    if (path != null) {
      setState(() {
        _isDownloaded = true;
        _localAudioPath = path;
      });
    } else {
      setState(() {
        _isDownloaded = false;
        _localAudioPath = null;
      });
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return [minutes, seconds].join(':');
  }

  AppBar _buildAppBar() {
    final int maxPageIndex = _maxPageIndexForCurrentList();
    final int totalPages = (maxPageIndex + 1).clamp(1, 9999);
    final int currentPageOneBased = (_currentPage + 1).clamp(1, totalPages);

    final int? currentMushafPage = (_searchQuery.isEmpty &&
            _mushafPageNumbers.isNotEmpty &&
            _currentPage >= 0 &&
            _currentPage < _mushafPageNumbers.length)
        ? _mushafPageNumbers[_currentPage]
        : null;

    final int? totalMushafPage =
        (_searchQuery.isEmpty && _mushafPageNumbers.isNotEmpty)
            ? _mushafPageNumbers.last
            : null;

    final String totalPagesLabel = (totalMushafPage != null)
        ? (isEnglish
            ? '$totalMushafPage'
            : _toArabicNumber(totalMushafPage, false))
        : (isEnglish ? '$totalPages' : _toArabicNumber(totalPages, false));

    final String currentOverTotalLabel =
        (currentMushafPage != null && totalMushafPage != null)
            ? (isEnglish
                ? '$currentMushafPage'
                : '${_toArabicNumber(currentMushafPage, false)}')
            : (isEnglish
                ? '$currentPageOneBased'
                : '${_toArabicNumber(currentPageOneBased, false)}');

    return AppBar(
      toolbarHeight: 80,
      backgroundColor: _primaryColor,
      elevation: 0,
      leadingWidth: 115,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () async {
              _audioPlayer.stop();
              await _saveReadingPosition();
              setState(() {
                _isFabMenuOpen = false;
              });
              if (mounted) Navigator.pop(context);
            },
          ),
          Text(
            totalPagesLabel,
            style: GoogleFonts.getFont(
              fontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white.withOpacity(0.9),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline, color: Colors.white),
            tooltip: isEnglish ? 'Tajweed Marks' : 'علامات التجويد',
            onPressed: () {
              setState(() {
                _isFabMenuOpen = false;
              });
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const TajweedMarksPage()),
              );
            },
          ),
        ],
      ),
      centerTitle: true,
      title: (_isMemorizationMode ||
              (_isTeacherMode && (_teacherListening || _teacherAwaitingAudio)))
          ? _buildAudioWaveformIndicator()
          : _isSearching
              ? Directionality(
                  textDirection: Globals.languageState!
                      ? TextDirection.ltr
                      : TextDirection.rtl,
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText:
                          isEnglish ? 'Search verses...' : 'ابحث في الآيات...',
                      hintStyle: const TextStyle(color: Colors.white70),
                      border: InputBorder.none,
                    ),
                    cursorColor: Colors.white,
                  ),
                )
              : Column(
                  children: [
                    Text(
                      isEnglish ? widget.surahName : widget.arabicName,
                      style: GoogleFonts.getFont(
                        fontFamily,
                        fontWeight: FontWeight.bold,
                        fontSize: 22,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '${isEnglish ? 'Surah' : 'سورة'} ${isEnglish ? widget.surahId : _toArabicNumber(widget.surahId, false)}',
                      style: GoogleFonts.getFont(
                        fontFamily,
                        fontSize: 14,
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
      actions: [
        if (!_isKhatmaSession)
          FutureBuilder<bool>(
            future: _isCurrentPageBookmarked(),
            builder: (context, snapshot) {
              final isBookmarked = snapshot.data ?? false;
              return IconButton(
                icon: Icon(
                  isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                  color: Colors.white,
                ),
                onPressed: _saveManualBookmark,
                tooltip: isEnglish ? 'Save bookmark' : 'حفظ صفحة',
              );
            },
          ),
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Center(
            child: Text(
              currentOverTotalLabel,
              style: GoogleFonts.getFont(
                fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white.withOpacity(0.9),
              ),
            ),
          ),
        ),
        IconButton(
          icon: Icon(_isSearching ? Icons.close : Icons.search,
              color: Colors.white),
          onPressed: () {
            setState(() {
              _isSearching = !_isSearching;
              if (!_isSearching) {
                _searchController.clear();
                _searchQuery = '';
                _filterVerses();
              }
            });
          },
        ),
      ],
    );
  }

  Widget _buildAudioWaveformIndicator() {
    return SizedBox(
      width: 150,
      height: 20,
      child: CustomPaint(
        painter: AudioWaveformPainter(
          soundHistory: _soundHistory,
          isActive: _isMemorizationMode || _isTeacherMode,
        ),
      ),
    );
  }

  Widget _buildMemorizationStatusBanner() {
    final isEnglish = Globals.languageState!;
    final totalVerses = verses?.length ?? 0;
    final nextVerseNumber = totalVerses > 0
        ? (_currentMemorizationVerseIndex + 1).clamp(1, totalVerses)
        : 1;

    String text;
    Color color;
    IconData icon;

    if (_lastIncorrectVerseNumber != null) {
      text = isEnglish
          ? 'Verse $_lastIncorrectVerseNumber incorrect — respeak it'
          : 'الآية ${_toArabicNumber(_lastIncorrectVerseNumber!, false)} غير صحيحة — أعدها';
      color = Colors.red;
      icon = Icons.replay;
    } else {
      text = isEnglish
          ? 'Recite verse $nextVerseNumber'
          : 'ردّد الآية ${_toArabicNumber(nextVerseNumber, false)}';
      color = _primaryColor;
      icon = Icons.mic;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.35), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: GoogleFonts.getFont(
                fontFamily,
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBasmala() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: _primaryColor.withOpacity(0.2),
            width: 1,
          ),
        ),
      ),
      child: Text(
        "بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ",
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily:
              arabicFontFamily, // Changed to use the same font family as verses
          fontSize: _fontSize + 4, // Slightly larger than verse font size
          fontWeight: FontWeight.bold,
          color: _primaryColor,
          height: 1.8,
        ),
      ),
    );
  }

  Widget _buildVerseRichTextWithFontSize(
      List<InlineSpan> spans, double fontSize) {
    return Container(
      padding: const EdgeInsets.all(12),
      child: RichText(
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
        text: TextSpan(
          children: spans,
          style: TextStyle(
            fontSize: fontSize,
            height: 2.0,
            fontFamily: arabicFontFamily,
            color: _textColor,
          ),
        ),
      ),
    );
  }

  double _measureSpansHeight({
    required List<InlineSpan> spans,
    required double maxWidth,
    required double fontSize,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        children: spans,
        style: TextStyle(
          fontSize: fontSize,
          height: 2.0,
          fontFamily: arabicFontFamily,
          color: _textColor,
        ),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.justify,
    );

    painter.layout(maxWidth: maxWidth);
    return painter.height;
  }

  double _autoFitFontSizeForPage({
    required List<InlineSpan> spans,
    required double maxWidth,
    required double targetHeight,
    required double baseFontSize,
  }) {
    if (targetHeight <= 0) return baseFontSize;

    final double min = baseFontSize;
    final double max = (baseFontSize * 1.8).clamp(baseFontSize, 48.0);

    final baseHeight = _measureSpansHeight(
      spans: spans,
      maxWidth: maxWidth,
      fontSize: baseFontSize,
    );

    if (baseHeight >= targetHeight * 0.92) {
      return baseFontSize;
    }

    double lo = min;
    double hi = max;
    double best = baseFontSize;

    for (int i = 0; i < 10; i++) {
      final mid = (lo + hi) / 2;
      final h = _measureSpansHeight(
        spans: spans,
        maxWidth: maxWidth,
        fontSize: mid,
      );

      if (h <= targetHeight) {
        best = mid;
        lo = mid;
      } else {
        hi = mid;
      }
    }

    return best;
  }

  // Alpha for verses that are still hidden (fades out when memorization starts)
  double _unrevealedTextAlpha(int verseIndex) {
    final start = _memorizationHideStartTime;
    if (start == null) return 0.0;
    final t = (DateTime.now().difference(start).inMilliseconds /
            _memorizationFadeDuration.inMilliseconds)
        .clamp(0.0, 1.0);
    return 1.0 - t; // 1 -> 0 (visible fades to hidden)
  }

  // Alpha for verses that were just recited (fades in progressively)
  double _revealedTextAlpha(int verseIndex) {
    final start = _verseRevealStartTimes[verseIndex];
    if (start == null) return 1.0;
    return (DateTime.now().difference(start).inMilliseconds /
            _memorizationFadeDuration.inMilliseconds)
        .clamp(0.0, 1.0); // 0 -> 1 (hidden fades to visible)
  }

  void _ensureFadeTimer() {
    if (_fadeTimer != null) return;
    _fadeTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) {
        _fadeTimer?.cancel();
        _fadeTimer = null;
        return;
      }
      final now = DateTime.now();
      var animating = false;
      if (_memorizationHideStartTime != null &&
          now.difference(_memorizationHideStartTime!) <
              _memorizationFadeDuration) {
        animating = true;
      }
      _verseRevealStartTimes.removeWhere(
          (_, start) => now.difference(start) >= _memorizationFadeDuration);
      if (_verseRevealStartTimes.isNotEmpty) animating = true;
      if (_teacherVerseAnimStart != null &&
          now.difference(_teacherVerseAnimStart!) < _memorizationFadeDuration) {
        animating = true;
      }
      if (animating) {
        setState(() {});
      } else {
        _fadeTimer?.cancel();
        _fadeTimer = null;
      }
    });
  }

  List<InlineSpan> _buildVerseSpans(List<Verse> versesToDisplay,
      {bool forMeasurement = false}) {
    final spans = <InlineSpan>[];
    var hasRevealedVerse = false;
    for (int i = 0; i < versesToDisplay.length; i++) {
      final verse = versesToDisplay[i];
      final verseNumber = verses!.indexOf(verse) + 1;
      final verseIndex = verseNumber - 1;
      final verseIcon = _toArabicNumber(verseNumber, true);
      final verseText = verse.textUthmani;

      if (_isMemorizationMode && !forMeasurement) {
        // Show verses before memorization start index normally
        if (verseIndex < _memorizationStartIndex) {
          hasRevealedVerse = true;
          final isSelected = _selectedVerse == verseNumber;
          spans.add(
            TextSpan(
              text: '$verseText ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: isSelected ? _primaryColor : _textColor,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
              recognizer: TapGestureRecognizer()
                ..onTap = () {
                  setState(() {
                    _selectedVerse = verseNumber;
                  });
                  _showVerseOptions('$verseText $verseIcon', verseNumber);
                },
            ),
          );
          spans.add(
            TextSpan(
              text: '$verseIcon ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: _fontSize + 2,
                shadows: [
                  Shadow(
                    color: _primaryColor.withOpacity(0.2),
                    blurRadius: 2,
                    offset: const Offset(1, 1),
                  ),
                ],
              ),
              recognizer: TapGestureRecognizer()
                ..onTap = () {
                  setState(() {
                    _selectedVerse = verseNumber;
                  });
                  _showVerseOptions('$verseText $verseIcon', verseNumber);
                },
            ),
          );
        } else if (_memorizedVerseIndices.contains(verseIndex)) {
          // الآية سُمّعت صح: تظهر بشكلها ومكانها العادي اللي قبل ما تختفي كانت ظاهرة بيه
          hasRevealedVerse = true;
          spans.add(
            TextSpan(
              text: '$verseText ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _textColor.withOpacity(_revealedTextAlpha(verseIndex)),
                fontWeight: FontWeight.normal,
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '$verseIcon ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: _fontSize + 2,
                shadows: [
                  Shadow(
                    color: _primaryColor.withOpacity(0.2),
                    blurRadius: 2,
                    offset: const Offset(1, 1),
                  ),
                ],
              ),
            ),
          );
        } else if (verseIndex == _currentMemorizationVerseIndex) {
          // الآية الحالية المطلوب تسميعها
          hasRevealedVerse = true;
          // نفس مقاس أي آية بالظبط: نص + رقم — مفيش أي عنصر زيادة
          // عشان الأرقام متتحركش. الحالة بتتعرض في الشريط الثابت فوق المصحف
          // ولون الرقم بيوضح الحالة (مش بيأثر على الحجم)
          spans.add(
            TextSpan(
              text: '$verseText ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _textColor.withOpacity(_unrevealedTextAlpha(verseIndex)),
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '$verseIcon ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: _fontSize + 2,
                shadows: [
                  Shadow(
                    color: _primaryColor.withOpacity(0.2),
                    blurRadius: 2,
                    offset: const Offset(1, 1),
                  ),
                ],
              ),
            ),
          );
        } else {
          // الآيات اللي لسه متسمعتش: النص بيختفي تدريجياً (fade out)
          // بس بيفضل موجود في الـ layout عشان يحافظ على مكان الآية
          spans.add(
            TextSpan(
              text: '$verseText ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _textColor.withOpacity(_unrevealedTextAlpha(verseIndex)),
              ),
            ),
          );
          spans.add(
            TextSpan(
              text: '$verseIcon ',
              style: TextStyle(
                fontFamily: arabicFontFamily,
                color: _primaryColor,
                fontWeight: FontWeight.bold,
                fontSize: _fontSize + 2,
                shadows: [
                  Shadow(
                    color: _primaryColor.withOpacity(0.2),
                    blurRadius: 2,
                    offset: const Offset(1, 1),
                  ),
                ],
              ),
            ),
          );
        }
      } else {
        // الوضع الطبيعي (بدون تسميع)
        final isSelected = _selectedVerse == verseNumber;

        // Add verse text
        spans.add(
          TextSpan(
            text: '$verseText ',
            style: TextStyle(
              fontFamily: arabicFontFamily,
              color: (isSelected ? _primaryColor : _textColor)
                  .withOpacity(_teacherVerseAlpha(verseIndex)),
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                setState(() {
                  _selectedVerse = verseNumber;
                });
                _showVerseOptions('$verseText $verseIcon', verseNumber);
              },
          ),
        );

        // Add verse number with enhanced styling
        spans.add(
          TextSpan(
            text: '$verseIcon ',
            style: TextStyle(
              fontFamily: arabicFontFamily,
              color: _primaryColor, // Use primary color for verse numbers
              fontWeight: FontWeight.bold,
              fontSize: _fontSize + 2, // Slightly larger than verse text
              shadows: [
                Shadow(
                  color: _primaryColor.withOpacity(0.2),
                  blurRadius: 2,
                  offset: const Offset(1, 1),
                ),
              ],
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                setState(() {
                  _selectedVerse = verseNumber;
                });
                _showVerseOptions('$verseText $verseIcon', verseNumber);
              },
          ),
        );
      }
    }

    if (_isMemorizationMode &&
        !forMeasurement &&
        !hasRevealedVerse &&
        versesToDisplay.isNotEmpty) {
      spans.insert(
        0,
        TextSpan(
          text: isEnglish
              ? '﴿ Recite previous page verses first ﴾\n\n'
              : '﴿ سمّع آيات الصفحة السابقة أولاً ﴾\n\n',
          style: GoogleFonts.getFont(
            fontFamily,
            color: _textColor.withOpacity(0.6),
            fontSize: 16,
          ),
        ),
      );
    }

    return spans;
  }

  void _showVerseOptions(String verseText, int verseNumber) {
    final verse = verses![verseNumber - 1];

    showModalBottomSheet(
      backgroundColor: Colors.transparent,
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _primaryColor,
                  _primaryColor.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(
                color: Colors.white.withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                // Decorative pattern
                Positioned(
                  top: -20,
                  right: -20,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -15,
                  left: -15,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),

                // Main content
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Header with icon and title
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.more_vert,
                              color: Colors.white,
                              size: 24,
                            ),
                          )
                              .animate()
                              .scale(delay: 200.ms, duration: 300.ms)
                              .then()
                              .shimmer(
                                  delay: 600.ms,
                                  duration: 1000.ms,
                                  color: Colors.white.withOpacity(0.3)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Text(
                              isEnglish ? 'Verse Options' : 'خيارات الآية',
                              style: GoogleFonts.getFont(
                                fontFamily,
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 4,
                                    offset: const Offset(1, 1),
                                  ),
                                ],
                              ),
                            ),
                          )
                              .animate()
                              .fadeIn(delay: 300.ms, duration: 400.ms)
                              .slideX(
                                  begin: isEnglish ? -0.3 : 0.3,
                                  end: 0,
                                  delay: 300.ms),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(height: 1, color: Colors.white24),
                      const SizedBox(height: 16),

                      // Play verse option
                      _buildOptionTile(
                        icon: Icons.play_arrow,
                        title: isEnglish ? 'Play Verse' : 'تشغيل الآية',
                        onTap: () {
                          Navigator.pop(context);
                          _playVerse(widget.surahId, verseNumber);
                        },
                        delay: 300,
                      ),

                      const SizedBox(height: 12),

                      // Share option
                      _buildOptionTile(
                        icon: Icons.share,
                        title: isEnglish ? 'Share' : 'مشاركة',
                        onTap: () {
                          Navigator.pop(context);
                          _shareVerse(verse, verseNumber);
                        },
                        delay: 400,
                      ),

                      const SizedBox(height: 12),

                      // Copy option
                      _buildOptionTile(
                        icon: Icons.copy,
                        title: isEnglish ? 'Copy' : 'نسخ',
                        onTap: () {
                          Navigator.pop(context);
                          Clipboard.setData(ClipboardData(text: verseText));
                          _showPrimarySnackBar(
                              isEnglish ? 'Copied to clipboard' : 'تم النسخ');
                        },
                        delay: 500,
                      ),

                      const SizedBox(height: 12),

                      // Tafsir option
                      _buildOptionTile(
                        icon: Icons.menu_book,
                        title: isEnglish ? 'Tafsir' : 'تفسير',
                        onTap: () {
                          Navigator.pop(context);
                          _showTafsirPage(verse, verseNumber);
                        },
                        delay: 550,
                      ),

                      const SizedBox(height: 12),

                      // Memorization option
                      _buildOptionTile(
                        icon: Icons.record_voice_over,
                        title: isEnglish ? 'Start Memorization' : 'بدء التسميع',
                        onTap: () {
                          Navigator.pop(context);
                          _startMemorizationFromVerse(
                              verseNumber - 1); // Convert to 0-based index
                        },
                        delay: 600,
                      ),

                      const SizedBox(height: 12),

                      // Quran Teacher option
                      _buildOptionTile(
                        icon: Icons.school,
                        title: isEnglish ? 'Start Teaching' : 'بدء التعليم',
                        onTap: () {
                          Navigator.pop(context);
                          _startTeacherFromVerse(
                              verseNumber - 1); // Convert to 0-based index
                        },
                        delay: 650,
                      ),

                      const SizedBox(height: 20),

                      // Cancel button
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            isEnglish ? 'Cancel' : 'إلغاء',
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ).animate().fadeIn(delay: 600.ms, duration: 400.ms),
                    ],
                  ),
                ),

                // Auto-dismiss indicator
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                  )
                      .animate(onPlay: (controller) => controller.repeat())
                      .scaleXY(
                          begin: 1.0,
                          end: 0.3,
                          duration: 2000.ms,
                          curve: Curves.easeInOut)
                      .then()
                      .scaleXY(
                          begin: 0.3,
                          end: 1.0,
                          duration: 2000.ms,
                          curve: Curves.easeInOut),
                ),
              ],
            ),
          )
              .animate()
              .slideY(
                  begin: 1.0,
                  end: 0.0,
                  duration: 500.ms,
                  curve: Curves.elasticOut)
              .fadeIn(duration: 500.ms),
        );
      },
    ).then((_) {
      setState(() {
        _selectedVerse = null;
      });
    });
  }

  Widget _buildOptionTile({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    required int delay,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: Colors.white,
            size: 20,
          ),
        ),
        title: Text(
          title,
          style: GoogleFonts.getFont(
            fontFamily,
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          color: Colors.white.withOpacity(0.7),
          size: 16,
        ),
        onTap: onTap,
      ),
    )
        .animate()
        .fadeIn(delay: delay.ms, duration: 400.ms)
        .slideX(begin: isEnglish ? -0.2 : 0.2, end: 0, delay: delay.ms);
  }

  Future<void> _playVerse(int surahId, int verseNumber) async {
    await _openSurahAudioPlayer(
      initialVerseNumber: verseNumber,
      pickerTitle: isEnglish ? 'Choose reciter for verse' : 'اختر القارئ للآية',
    );
  }

  Future<String?> _pickVerseReaderKey({String? title}) async {
    // Filter out specific readers for verse playback
    final verseReaders = _audioReaders.where((reader) {
      final key = reader['key'];
      // Exclude these readers from verse playback
      return key != 'maher' && key != 'sds' && key != 'yasser';
    }).toList();
    final downloadedReaderKeys = <String>{};
    for (final reader in verseReaders) {
      final key = reader['key']!;
      if (await _getLocalPathForReader(key) != null) {
        downloadedReaderKeys.add(key);
      }
    }

    final selectedKey = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Directionality(
          textDirection: isEnglish ? TextDirection.ltr : TextDirection.rtl,
          child: Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxHeight: 520),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    _primaryColor,
                    _primaryColor.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
                border: Border.all(
                  color: Colors.white.withOpacity(0.2),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -20,
                    right: -20,
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.1),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -15,
                    left: -15,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.08),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.record_voice_over,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                title ??
                                    (isEnglish
                                        ? 'Choose reciter for verse'
                                        : 'اختر القارئ للآية'),
                                style: GoogleFonts.getFont(
                                  fontFamily,
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black.withOpacity(0.2),
                                      blurRadius: 4,
                                      offset: const Offset(1, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Divider(height: 1, color: Colors.white24),
                        const SizedBox(height: 16),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              children: verseReaders.map((reader) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.2),
                                        width: 1,
                                      ),
                                    ),
                                    child: ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 8),
                                      leading: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(0.2),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: const Icon(
                                          Icons.person,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                        reader[isEnglish ? 'en' : 'ar'] ?? '',
                                        style: GoogleFonts.getFont(
                                          fontFamily,
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      trailing: downloadedReaderKeys
                                              .contains(reader['key'])
                                          ? const Icon(
                                              Icons.check_circle,
                                              color: Colors.white,
                                            )
                                          : null,
                                      onTap: () {
                                        Navigator.of(context)
                                            .pop(reader['key']);
                                      },
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    return selectedKey;
  }

  Future<int> _getGlobalVerseNumber(int surahId, int verseNumber) async {
    // Calculate global verse number (1 to 6236)
    // This is a simplified calculation - you may need to adjust based on your data
    final chapters = await SurahsListServices.loadLocalChapters();
    int globalVerseNumber = verseNumber;

    for (final chapter in chapters.chapters) {
      if (chapter.id < surahId) {
        globalVerseNumber += chapter.versesCount;
      } else {
        break;
      }
    }

    return globalVerseNumber;
  }

  void _shareVerse(Verse verse, int verseNumber) {
    final arabicNumber = _toArabicNumber(verseNumber, false);
    final verseTextWithNumber =
        '${verse.textUthmani.trim()} (${_toArabicNumber(verseNumber, false)})';

    final surahName = isEnglish ? widget.surahName : widget.arabicName;

    final shareText = isEnglish
        ? '$verseTextWithNumber\n\n${widget.arabicName}، الآية $arabicNumber\n\nQuran Verse - ${widget.surahName} $verseNumber\n\nShared via Siraj - سِرَاچ\nDownload the app: https://play.google.com/store/apps/details?id=com.youssef.islamic_app'
        : '$verseTextWithNumber\n\n${widget.arabicName}، الآية $arabicNumber\n\n- مشاركة من Siraj - سِرَاچ\nحمل التطبيق: https://play.google.com/store/apps/details?id=com.youssef.islamic_app';

    final shareSubject = isEnglish
        ? 'Quran Verse - ${widget.surahName} $verseNumber'
        : 'آية قرآنية - ${widget.arabicName} $arabicNumber';

    Share.share(shareText, subject: shareSubject);
  }

  void _showTafsirPage(Verse verse, int verseNumber) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TafsirPage(
          verse: verse,
          verseNumber: verseNumber,
          surahName: widget.surahName,
          arabicName: widget.arabicName,
        ),
      ),
    );
  }

  Widget _buildSearchResultsInfo() {
    if (_searchQuery.isEmpty || filteredVerses == null) return const SizedBox();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: _primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        isEnglish
            ? '${filteredVerses!.length} verses found'
            : 'تم العثور على ${filteredVerses!.length} آية',
        style: GoogleFonts.getFont(
          fontFamily,
          color: _primaryColor,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (verses == null) return Container();

    final maxPage = _maxPageIndexForCurrentList();
    final pageCount = maxPage + 1;
    final hasPreviousSurahPage = _canSwipeToPreviousSurah;
    final hasNextSurahPage = _canSwipeToNextSurah;
    final prevOffset = hasPreviousSurahPage ? 1 : 0;
    final totalPageCount = prevOffset + pageCount + (hasNextSurahPage ? 1 : 0);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            backgroundColor.withOpacity(0.9),
            backgroundColor.withOpacity(0.7),
          ],
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                // Main content with staggered animations
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Scroll instruction message
                      if (_showScrollInstruction)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                _primaryColor.withOpacity(0.1),
                                _primaryColor.withOpacity(0.05),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _primaryColor.withOpacity(0.2),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.swipe_vertical,
                                    color: _primaryColor,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      isEnglish
                                          ? 'Swipe left or right to navigate between pages'
                                          : 'اسحب يساراً أو يميناً للتنقل بين الصفحات',
                                      style: GoogleFonts.getFont(
                                        fontFamily,
                                        color: _primaryColor,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () {
                                      setState(() {
                                        _showScrollInstruction = false;
                                      });
                                    },
                                    style: TextButton.styleFrom(
                                      backgroundColor:
                                          _primaryColor.withOpacity(0.1),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 16, vertical: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      isEnglish ? 'Understand' : 'فهمت',
                                      style: GoogleFonts.getFont(
                                        fontFamily,
                                        color: _primaryColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ).animate().fadeIn(delay: 100.ms).slideY(
                              begin: -0.2,
                              end: 0,
                              curve: Curves.easeOutCubic,
                              duration: 400.ms,
                            ),
                      // Basmala for first page (excluding Surah 1 and 9)
                      if (widget.surahId != 9 &&
                          widget.surahId != 1 &&
                          _currentPage == 0)
                        _buildBasmala().animate().fadeIn(delay: 100.ms).slideY(
                              begin: 0.2,
                              end: 0,
                              curve: Curves.easeOutCubic,
                              duration: 400.ms,
                            ),
                      const SizedBox(height: 8),
                      _buildSearchResultsInfo()
                          .animate()
                          .fadeIn(delay: 200.ms)
                          .scaleXY(
                            begin: 0.9,
                            end: 1,
                            curve: Curves.elasticOut,
                          ),
                      if (_isMemorizationMode) _buildMemorizationStatusBanner(),
                      if (_isTeacherMode) _buildTeacherStatusBanner(),
                      const SizedBox(height: 16),
                      Expanded(
                        child: PageView.builder(
                          reverse: true,
                          controller: _pageController,
                          itemCount: totalPageCount,
                          onPageChanged: (index) {
                            if (hasPreviousSurahPage && index == 0) {
                              if (_isNavigatingToAdjacentSurah) return;
                              setState(() {
                                _isNavigatingToAdjacentSurah = true;
                              });

                              if (_allowPositionSaving &&
                                  _searchQuery.isEmpty) {
                                _saveScrollOffsetForPage(_currentPage);
                                _saveLastPage();
                              }

                              Future.delayed(const Duration(milliseconds: 220),
                                  () {
                                if (!mounted || _isDisposed) return;
                                final settledPage = _pageController.hasClients
                                    ? (_pageController.page?.round() ?? index)
                                    : index;
                                if (settledPage == 0 &&
                                    _previousSurah != null) {
                                  _navigateToSurah(
                                    _previousSurah!,
                                    startAtLastPage: true,
                                  );
                                } else {
                                  setState(() {
                                    _isNavigatingToAdjacentSurah = false;
                                  });
                                }
                              });
                              return;
                            }

                            if (hasNextSurahPage &&
                                index >= prevOffset + pageCount) {
                              if (_isNavigatingToAdjacentSurah) return;
                              setState(() {
                                _isNavigatingToAdjacentSurah = true;
                              });

                              if (_allowPositionSaving &&
                                  _searchQuery.isEmpty) {
                                _saveScrollOffsetForPage(_currentPage);
                                _saveLastPage();
                              }

                              Future.delayed(const Duration(milliseconds: 220),
                                  () {
                                if (!mounted || _isDisposed) return;
                                final settledPage = _pageController.hasClients
                                    ? (_pageController.page?.round() ?? index)
                                    : index;
                                if (settledPage >= prevOffset + pageCount &&
                                    _nextSurah != null) {
                                  _navigateToSurah(_nextSurah!);
                                } else {
                                  setState(() {
                                    _isNavigatingToAdjacentSurah = false;
                                  });
                                }
                              });
                              return;
                            }

                            final realIndex = index - prevOffset;

                            // Hide scroll instruction when user scrolls
                            if (_showScrollInstruction) {
                              setState(() {
                                _showScrollInstruction = false;
                              });
                            }

                            // Save offset of the page we are leaving (only if allowed)
                            if (_allowPositionSaving && _searchQuery.isEmpty) {
                              _saveScrollOffsetForPage(_currentPage);
                            }

                            setState(() {
                              _currentPage = realIndex;
                            });

                            // Always update saved last page when not searching, regardless of position saving
                            if (_searchQuery.isEmpty) {
                              _savedLastPage = realIndex;
                            }

                            // Save the new page number (only if allowed)
                            if (_allowPositionSaving) {
                              _saveLastPage();
                            }

                            // Load offset for the new page only if we are supposed to restore position
                            if (_shouldSavePosition) {
                              _loadScrollOffsetForPage(_currentPage)
                                  .then((value) {
                                _pendingRestoreOffset = value;
                                _restoreScrollForCurrentPage();
                              });
                            }
                            // Check for juz verses on page change

                            _checkAndShowJuzDialog();
                          },
                          itemBuilder: (context, index) {
                            if (hasPreviousSurahPage && index == 0) {
                              return _buildSurahTransitionBookPage(
                                _previousSurah!,
                                isNext: false,
                              );
                            }

                            if (hasNextSurahPage &&
                                index >= prevOffset + pageCount) {
                              return _buildSurahTransitionBookPage(
                                _nextSurah!,
                                isNext: true,
                              );
                            }

                            final realIndex = index - prevOffset;
                            final items = _pageItemsForIndex(realIndex);
                            final controller =
                                _scrollControllerForPage(realIndex);
                            return LayoutBuilder(
                              builder: (context, constraints) {
                                const bottomPadding = 80.0;
                                const containerOuterPadding = 5.0;
                                const richTextPadding = 12.0;
                                final availableHeight =
                                    (constraints.maxHeight - bottomPadding)
                                        .clamp(0.0, double.infinity);
                                final availableWidth = (constraints.maxWidth -
                                        (containerOuterPadding * 2) -
                                        (richTextPadding * 2))
                                    .clamp(0.0, double.infinity);

                                final spans = _buildVerseSpans(items);
                                // في وضع التسميع: قياس الحجم على النص الكامل
                                // عشان أرقام الآيات تحتفظ بنفس حجمها ومكانها
                                final sizingSpans = _isMemorizationMode
                                    ? _buildVerseSpans(items,
                                        forMeasurement: true)
                                    : spans;
                                final fittedFontSize = _autoFitFontSizeForPage(
                                  spans: sizingSpans,
                                  maxWidth: availableWidth,
                                  targetHeight: availableHeight,
                                  baseFontSize: _fontSize,
                                );

                                return Listener(
                                  onPointerDown: (_) {
                                    if (_isAutoScrolling) {
                                      _pauseAutoScroll();
                                    }
                                  },
                                  onPointerUp: (_) {
                                    if (_wasAutoScrollingBeforeTouch) {
                                      _resumeAutoScroll();
                                    }
                                  },
                                  child: CustomScrollView(
                                    controller: controller,
                                    physics: const BouncingScrollPhysics(),
                                    slivers: [
                                      SliverFillRemaining(
                                        hasScrollBody: false,
                                        child: Column(
                                          children: [
                                            Container(
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withOpacity(0.2),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                border: Border.all(
                                                  color: primaryColor
                                                      .withOpacity(0.2),
                                                  width: 1,
                                                ),
                                              ),
                                              padding: const EdgeInsets.all(5),
                                              child:
                                                  _buildVerseRichTextWithFontSize(
                                                          spans, fittedFontSize)
                                                      .animate()
                                                      .fadeIn(delay: 150.ms),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                // Juz dialog overlay
                _buildJuzDialog(),
              ],
            ),
          ),

          if (_isKhatmaSession &&
              widget.surahId == 114 &&
              _searchQuery.isEmpty &&
              _currentPage == _maxPageIndexForCurrentList())
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    final prefs = await SharedPreferences.getInstance();
                    await prefs.setString('khatma_state', 'inactive');
                    await prefs.setBool('khatma_enabled', false);
                    await prefs.remove('khatma_last_surah');
                    await prefs.remove('khatma_last_page');
                    await prefs.remove('khatma_last_offset');

                    if (!mounted) return;

                    await showDialog<void>(
                      context: context,
                      builder: (dialogContext) {
                        return Dialog(
                          insetPadding: const EdgeInsets.symmetric(
                              horizontal: 18, vertical: 18),
                          backgroundColor: Colors.transparent,
                          child: Container(
                            constraints: const BoxConstraints(
                              maxWidth: 400, // Fixed width
                              maxHeight: 500, // Fixed height
                            ),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  _primaryColor,
                                  _primaryColor.withOpacity(0.8),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: [
                                BoxShadow(
                                  color: _primaryColor.withOpacity(0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                              border: Border.all(
                                color: Colors.white.withOpacity(0.2),
                                width: 1,
                              ),
                            ),
                            child: Stack(
                              children: [
                                // Decorative pattern
                                Positioned(
                                  top: -20,
                                  right: -20,
                                  child: Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withOpacity(0.1),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: -15,
                                  left: -15,
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withOpacity(0.08),
                                    ),
                                  ),
                                ),

                                // Main content
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(18, 18, 10, 8),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceAround,
                                        children: [
                                          IconButton(
                                            onPressed: () =>
                                                Navigator.pop(dialogContext),
                                            icon: const Icon(Icons.close),
                                            color: Colors.white,
                                          ),
                                          const Spacer(),
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color:
                                                  Colors.white.withOpacity(0.2),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: const Icon(
                                              Icons.auto_awesome,
                                              color: Colors.white,
                                              size: 24,
                                            ),
                                          )
                                              .animate()
                                              .scale(
                                                  delay: 200.ms,
                                                  duration: 300.ms)
                                              .then()
                                              .shimmer(
                                                  delay: 600.ms,
                                                  duration: 1000.ms,
                                                  color: Colors.white
                                                      .withOpacity(0.3)),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              isEnglish
                                                  ? 'Khatma Dua'
                                                  : 'دعاء ختم القرآن',
                                              style: GoogleFonts.getFont(
                                                fontFamily,
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                                shadows: [
                                                  Shadow(
                                                    color: Colors.black
                                                        .withOpacity(0.2),
                                                    blurRadius: 4,
                                                    offset: const Offset(1, 1),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          )
                                              .animate()
                                              .fadeIn(
                                                  delay: 300.ms,
                                                  duration: 400.ms)
                                              .slideX(
                                                  begin: isEnglish ? -0.3 : 0.3,
                                                  end: 0,
                                                  delay: 300.ms),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      const Divider(
                                          height: 1, color: Colors.white24),
                                      Flexible(
                                        child: StatefulBuilder(
                                          builder: (context, setState) {
                                            return Column(
                                              children: [
                                                Container(
                                                  constraints:
                                                      const BoxConstraints(
                                                    maxHeight:
                                                        280, // Reduced height for message space
                                                  ),
                                                  child: PageView.builder(
                                                    itemCount:
                                                        _khatmaDuaPages.length,
                                                    controller:
                                                        PageController(),
                                                    scrollDirection: isEnglish
                                                        ? Axis.horizontal
                                                        : Axis.horizontal,
                                                    reverse:
                                                        !isEnglish, // Scroll from left to right for Arabic
                                                    itemBuilder:
                                                        (context, pageIndex) {
                                                      return Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .fromLTRB(
                                                                8, 14, 8, 16),
                                                        child: Text(
                                                          textAlign:
                                                              TextAlign.center,
                                                          _khatmaDuaPages[
                                                              pageIndex],
                                                          style: GoogleFonts
                                                              .getFont(
                                                            fontFamily,
                                                            fontSize: 14.5,
                                                            height: 1.9,
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            shadows: [
                                                              Shadow(
                                                                color: Colors
                                                                    .black
                                                                    .withOpacity(
                                                                        0.2),
                                                                blurRadius: 2,
                                                                offset:
                                                                    const Offset(
                                                                        1, 1),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                                const SizedBox(height: 12),

                                                // Scroll instruction message
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 16,
                                                      vertical: 8),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withOpacity(0.1),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                  ),
                                                  child: Text(
                                                    isEnglish
                                                        ? '← Swipe right for next page | Swipe left for previous →'
                                                        : '← اسحب لليمين للصفحة التالية | اسحب لليسار للصفحة السابقة →',
                                                    textAlign: TextAlign.center,
                                                    style: GoogleFonts.getFont(
                                                      fontFamily,
                                                      color: Colors.white
                                                          .withOpacity(0.8),
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Auto-dismiss indicator
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );

                    if (mounted) Navigator.pop(context);
                  },
                  child: Text(
                    isEnglish ? 'Finish Khatma' : 'إنهاء الختمة',
                    style: GoogleFonts.getFont(
                      fontFamily,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

          // Enhanced audio controls animation
          _buildAudioControls().animate().fadeIn(delay: 400.ms).slideY(
                begin: 1,
                end: 0,
                curve: Curves.easeOut,
                duration: 500.ms,
              ),
        ],
      ),
    );
  }

  Widget _buildJuzDialog() {
    if (!_isJuzDialogVisible || _currentJuzNumber == null) {
      return const SizedBox.shrink();
    }

    return Positioned(
      bottom: 50,
      left: 60,
      right: 60,
      child: Container(
        constraints: const BoxConstraints(minHeight: 80),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _primaryColor,
              _primaryColor.withOpacity(0.8),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _primaryColor.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: Colors.white.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Stack(
          children: [
            // Decorative pattern
            Positioned(
              top: -20,
              right: -20,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.1),
                ),
              ),
            ),
            Positioned(
              bottom: -15,
              left: -15,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
            ),

            // Main content
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // Juz icon with animation
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.bookmark,
                      color: Colors.white,
                      size: 24,
                    ),
                  )
                      .animate()
                      .scale(delay: 200.ms, duration: 300.ms)
                      .then()
                      .shimmer(
                          delay: 600.ms,
                          duration: 1000.ms,
                          color: Colors.white.withOpacity(0.3)),

                  const SizedBox(width: 16),

                  // Juz text
                  Directionality(
                    textDirection:
                        isEnglish ? TextDirection.ltr : TextDirection.rtl,
                    child: Align(
                      alignment: isEnglish
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Text(
                        isEnglish
                            ? 'Juz ${_currentJuzNumber}'
                            : 'الجزء ${_toArabicNumber(int.parse(_currentJuzNumber!), false)}',
                        style: GoogleFonts.getFont(
                          fontFamily,
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 4,
                              offset: const Offset(1, 1),
                            ),
                          ],
                        ),
                        textAlign: isEnglish ? TextAlign.left : TextAlign.right,
                      ),
                    ),
                  ).animate().fadeIn(delay: 300.ms, duration: 400.ms).slideX(
                      begin: isEnglish ? -0.3 : 0.3, end: 0, delay: 300.ms),

                  const Spacer(),

                  // Progress indicator
                  Container(
                    width: 4,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: 4,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      )
                          .animate()
                          .slideY(
                              begin: 1.0,
                              end: 0.0,
                              delay: 500.ms,
                              duration: 800.ms,
                              curve: Curves.easeOutBack)
                          .then()
                          .animate(
                              onPlay: (controller) =>
                                  controller.repeat(reverse: true))
                          .shimmer(
                              duration: 2000.ms,
                              color: Colors.white.withOpacity(0.6)),
                    ),
                  ),
                ],
              ),
            ),

            // Auto-dismiss indicator
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              )
                  .animate(onPlay: (controller) => controller.repeat())
                  .scaleXY(
                      begin: 1.0,
                      end: 0.3,
                      duration: 2000.ms,
                      curve: Curves.easeInOut)
                  .then()
                  .scaleXY(
                      begin: 0.3,
                      end: 1.0,
                      duration: 2000.ms,
                      curve: Curves.easeInOut),
            ),
          ],
        ),
      )
          .animate()
          .slideY(
              begin: 1.0, end: 0.0, duration: 500.ms, curve: Curves.elasticOut)
          .fadeIn(duration: 500.ms)
          .then()
          .animate(onPlay: (controller) => controller.repeat(reverse: true))
          .shimmer(duration: 3000.ms, color: Colors.white.withOpacity(0.1)),
    );
  }

  Widget _buildAudioControls() {
    final bool hasDuration = _duration.inSeconds > 0;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeIn,
      switchOutCurve: Curves.easeOut,
      child: _showAudioControls
          ? Container(
              key: const ValueKey('audioControlsVisible'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                  color: _cardColor,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, -2),
                    ),
                  ],
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16))),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isDownloading)
                    Column(
                      children: [
                        LinearProgressIndicator(
                          value: _downloadProgress.clamp(0.0, 1.0),
                          backgroundColor: _primaryColor.withOpacity(0.1),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(_primaryColor),
                          minHeight: 2,
                        ),
                        Text(
                          '${(_downloadProgress * 100).toStringAsFixed(0)}%',
                          style: GoogleFonts.getFont(
                            fontFamily,
                            color: _primaryColor,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  if (hasDuration)
                    SliderTheme(
                      data: SliderThemeData(
                        overlayShape: SliderComponentShape.noOverlay,
                        thumbShape:
                            const RoundSliderThumbShape(enabledThumbRadius: 8),
                      ),
                      child: Slider(
                        value: _position.inSeconds
                            .clamp(0, _duration.inSeconds)
                            .toDouble(),
                        min: 0,
                        max: _duration.inSeconds.toDouble(),
                        onChanged: (value) async {
                          await _audioPlayer
                              .seek(Duration(seconds: value.toInt()));
                        },
                        activeColor: _primaryColor,
                        inactiveColor: _primaryColor.withOpacity(0.3),
                      ),
                    ),
                  if (hasDuration)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _formatDuration(_position),
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: _textColor,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            _formatDuration(_duration),
                            style: GoogleFonts.getFont(
                              fontFamily,
                              color: _textColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: _primaryColor,
                        child: IconButton(
                          icon: Icon(
                            _isPlaying ? Icons.pause : Icons.play_arrow,
                            color: Colors.white,
                            size: 32,
                          ),
                          onPressed: () {
                            if (_isPlaying) {
                              _pauseSurah();
                            } else if (_playerState == PlayerState.paused) {
                              _audioPlayer.resume();
                            } else {
                              _playSurah();
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Tooltip(
                        message: isEnglish ? 'Stop' : 'إيقاف',
                        child: IconButton(
                          icon: Icon(
                            Icons.stop,
                            color: _primaryColor,
                            size: 28,
                          ),
                          onPressed: _stopSurah,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
          )
              .animate(onPlay: (controller) => controller.repeat())
              .rotate(duration: 2000.ms),
          const SizedBox(height: 16),
          Text(
            isEnglish ? 'Loading Surah...' : 'جاري تحميل السورة...',
            style: GoogleFonts.getFont(
              fontFamily,
              color: _textColor,
            ),
          ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.5),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, color: _primaryColor, size: 48)
              .animate()
              .shake(duration: 600.ms)
              .then()
              .scaleXY(end: 1.1, duration: 300.ms)
              .then()
              .scaleXY(end: 1.0, duration: 300.ms),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: GoogleFonts.getFont(
                fontFamily,
                color: _textColor,
                fontSize: 16,
              ),
            ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.5),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadVerses,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              isEnglish ? 'Retry' : 'إعادة المحاولة',
              style: GoogleFonts.getFont(
                fontFamily,
                color: Colors.white,
              ),
            ),
          ).animate(delay: 500.ms).scaleXY(
                begin: 0.8,
                end: 1,
                curve: Curves.elasticOut,
              ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return _buildLoading();
    } else if (errorMessage.isNotEmpty) {
      return _buildError();
    } else {
      return _buildContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _onWillPop,
      child: Scaffold(
        backgroundColor: _cardColor,
        appBar: _buildAppBar(),
        body: SafeArea(
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light.copyWith(
              statusBarColor: _primaryColor,
              systemNavigationBarColor: _cardColor,
            ),
            child: _buildBody(),
          ),
        ),
        floatingActionButton: AnimatedOpacity(
          opacity: _isJuzDialogVisible ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 300),
          child: IgnorePointer(
            ignoring: _isJuzDialogVisible,
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.only(
                bottom: _showAudioControls ? 130 : 0,
                right: 8,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Menu items (only when open - completely removed from tree when closed)
                  if (_isFabMenuOpen) ...[
                    FloatingActionButton(
                      heroTag: 'first_page',
                      mini: true,
                      backgroundColor: _primaryColor,
                      tooltip: isEnglish ? 'First page' : 'الصفحة الأولى',
                      onPressed: () {
                        setState(() {
                          _isFabMenuOpen = false;
                        });
                        _goToFirstPage();
                      },
                      child: const Icon(
                        Icons.arrow_forward,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton(
                      heroTag: 'zoom_out',
                      mini: true,
                      backgroundColor: _primaryColor,
                      onPressed: () {
                        setState(() {
                          if (_fontSize > 16) {
                            _fontSize -= 2;
                          }
                        });
                      },
                      child: const Icon(
                        Icons.zoom_out,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton(
                      heroTag: 'zoom_in',
                      mini: true,
                      backgroundColor: _primaryColor,
                      onPressed: () {
                        setState(() {
                          if (_fontSize < 36) {
                            _fontSize += 2;
                          }
                        });
                      },
                      child: const Icon(
                        Icons.zoom_in,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton(
                      heroTag: 'play',
                      mini: true,
                      backgroundColor: _primaryColor,
                      onPressed: _isPlayButtonLoading
                          ? null
                          : () {
                              setState(() {
                                _isFabMenuOpen = false;
                              });
                              if (_isPlaying) {
                                _stopSurah();
                              } else {
                                _playSurah();
                              }
                            },
                      child: _isPlayButtonLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Icon(
                              _isPlaying ? Icons.stop : Icons.play_arrow,
                              color: Colors.white,
                            ),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton(
                      heroTag: 'autoscroll',
                      mini: true,
                      backgroundColor:
                          _isAutoScrolling ? Colors.orange : _primaryColor,
                      tooltip: _isAutoScrolling
                          ? (isEnglish
                              ? 'Stop auto-scroll'
                              : 'إيقاف التمرير التلقائي')
                          : (isEnglish
                              ? 'Start auto-scroll (long press for speed)'
                              : 'بدء التمرير التلقائي (اضغط مطولاً للسرعة)'),
                      onPressed: () {
                        setState(() {
                          _isFabMenuOpen = false;
                        });
                        _toggleAutoScroll();
                      },
                      child: GestureDetector(
                        onLongPress: () {
                          setState(() {
                            _isFabMenuOpen = false;
                          });
                          _showSpeedControlDialog();
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Icon(
                          _isAutoScrolling ? Icons.pause : Icons.swipe_down,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton(
                      heroTag: 'memorization',
                      mini: true,
                      backgroundColor:
                          _isMemorizationMode ? Colors.red : _primaryColor,
                      tooltip: _isMemorizationMode
                          ? (isEnglish ? 'Stop Memorization' : 'إيقاف التسميع')
                          : (isEnglish ? 'Memorization' : 'التسميع'),
                      onPressed: () {
                        setState(() {
                          _isFabMenuOpen = false;
                        });
                        if (_isMemorizationMode) {
                          _stopMemorizationMode();
                        } else {
                          _startMemorizationMode();
                        }
                      },
                      child: GestureDetector(
                        onLongPress: () {
                          if (!_isMemorizationMode) {
                            _showMemorizationResumeDialog();
                          }
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Icon(
                          _isMemorizationMode
                              ? Icons.stop
                              : Icons.record_voice_over,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FloatingActionButton(
                      heroTag: 'teacher',
                      mini: true,
                      backgroundColor:
                          _isTeacherMode ? Colors.teal : _primaryColor,
                      tooltip: _isTeacherMode
                          ? (isEnglish
                              ? 'Stop Quran Teacher'
                              : 'إيقاف مصحف المعلم')
                          : (isEnglish ? 'Quran Teacher' : 'مصحف المعلم'),
                      onPressed: () {
                        setState(() {
                          _isFabMenuOpen = false;
                        });
                        _toggleTeacherMode();
                      },
                      child: Icon(
                        _isTeacherMode ? Icons.stop : Icons.school,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  // Main FAB menu button (always visible)
                  FloatingActionButton(
                    heroTag: 'fab_menu',
                    backgroundColor: _primaryColor,
                    onPressed: () {
                      setState(() {
                        _isFabMenuOpen = !_isFabMenuOpen;
                      });
                    },
                    child: Icon(
                      _isFabMenuOpen ? Icons.close : Icons.menu,
                      color: Colors.white,
                    ),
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

/// Custom painter for audio waveform visualization
class AudioWaveformPainter extends CustomPainter {
  final List<double> soundHistory;
  final bool isActive;

  AudioWaveformPainter({
    required this.soundHistory,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;

    if (soundHistory.isEmpty || !isActive) {
      // Draw idle state - animated flat line with subtle wave
      final paint = Paint()
        ..color = Colors.white.withOpacity(1.0)
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round;

      // Draw a subtle animated wave for idle state
      final path = Path();
      path.moveTo(0, centerY);

      for (double x = 0; x <= size.width; x += 1) {
        final wave = sin(x * 0.06) * 6;
        path.lineTo(x, centerY + wave);
      }

      canvas.drawPath(path, paint);
      return;
    }

    // Draw waveform bars
    final barCount = soundHistory.length;
    final totalWidth = size.width;
    final barWidth = totalWidth / barCount;
    final barSpacing = barWidth * 0.1;
    final actualBarWidth = barWidth - barSpacing;

    for (int i = 0; i < barCount; i++) {
      final level = soundHistory[i];
      // Normalize and amplify the level for better visualization
      final normalizedLevel = (level * 3.0).clamp(0.0, 1.0);
      final barHeight =
          (normalizedLevel * size.height * 1.0).clamp(12.0, size.height);
      final x = i * barWidth + (barWidth - actualBarWidth) / 2;

      // Color gradient based on level - all white with varying opacity
      final opacity = 1.0;
      final color = Colors.white.withOpacity(opacity);

      // Draw rounded bar
      final paint = Paint()
        ..color = color
        ..strokeWidth = actualBarWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        Offset(x + actualBarWidth / 2, centerY - barHeight / 2),
        Offset(x + actualBarWidth / 2, centerY + barHeight / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true; // Always repaint for smooth animation
  }
}
