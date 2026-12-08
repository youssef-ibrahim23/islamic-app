import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:islamic_app/data/mushaf_page_map.dart';
import 'package:islamic_app/globals.dart';
import 'package:islamic_app/models/verse.dart';
import 'package:islamic_app/services/mp3_duration_helper.dart';
import 'package:islamic_app/widgets/app_them.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

enum _RepeatMode { none, verse, surah }

/// Dedicated full-Surah verse-by-verse audio player page.
/// Downloads/caches all Surah verse audio files once up front, then plays
/// them seamlessly back-to-back without per-verse loading pauses.
class SurahAudioPlayerPage extends StatefulWidget {
  final int surahId;
  final String surahName;
  final String arabicName;
  final List<Verse> verses;
  final String readerKey;
  final String readerNameAr;
  final String readerNameEn;
  final String edition;
  final String bitrate;
  final int firstGlobalVerseNumber;
  final int? initialVerseNumber;

  const SurahAudioPlayerPage({
    super.key,
    required this.surahId,
    required this.surahName,
    required this.arabicName,
    required this.verses,
    required this.readerKey,
    required this.readerNameAr,
    required this.readerNameEn,
    required this.edition,
    required this.bitrate,
    required this.firstGlobalVerseNumber,
    this.initialVerseNumber,
  });

  @override
  State<SurahAudioPlayerPage> createState() => _SurahAudioPlayerPageState();
}

class _SurahAudioPlayerPageState extends State<SurahAudioPlayerPage>
    with SingleTickerProviderStateMixin {
  final AudioPlayer _playerA = AudioPlayer();
  final AudioPlayer _playerB = AudioPlayer();
  late AudioPlayer _activePlayer;
  late AudioPlayer _standbyPlayer;

  late final AnimationController _discController;
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );
  CancelToken _downloadCancelToken = CancelToken();

  final Map<int, String> _verseFilePaths = {};
  final Map<int, Duration> _verseDurations = {};
  final Map<int, Duration> _verseStartOffsets = {};
  Duration _totalSurahDuration = Duration.zero;
  final List<StreamSubscription<dynamic>> _subscriptions = [];

  late int _currentVerseNumber;
  bool _isPreparingAudio = true;
  String? _loadErrorMessage;
  int _downloadedCount = 0;

  bool _isPlaying = false;
  bool _isVerseVisible = true;
  bool _isSeeking = false;
  double _seekPreviewSeconds = 0.0;
  bool _completedAtEnd = false;
  _RepeatMode _repeatMode = _RepeatMode.none;

  bool get _stopAfterCurrentVerse => widget.initialVerseNumber != null;

  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  Duration _pendingStartPosition = Duration.zero;
  Duration _lastPeriodicSavedPosition = Duration.zero;

  int? _preloadedVerseNumber;
  bool _preloadedReady = false;
  Duration _preloadedDuration = Duration.zero;

  int _playRequestId = 0;
  bool _isDisposed = false;

  bool get isEnglish => Globals.languageState ?? true;
  String get fontFamily => isEnglish ? 'Roboto' : 'Tajawal';

  @override
  void initState() {
    super.initState();
    _activePlayer = _playerA;
    _standbyPlayer = _playerB;
    _currentVerseNumber =
        (widget.initialVerseNumber ?? 1).clamp(1, widget.verses.length);
    _discController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    _setupAudioListeners();
    _prepareAllSurahVerses();
  }

  String get _readerPositionPrefsKey =>
      'surah_audio_pos_${widget.surahId}_${widget.readerKey}';
  String get _surahLastVersePrefsKey =>
      'surah_audio_last_verse_${widget.surahId}';

  Future<void> _loadSavedPlaybackPosition() async {
    if (widget.initialVerseNumber != null) {
      _currentVerseNumber =
          widget.initialVerseNumber!.clamp(1, widget.verses.length);
      _pendingStartPosition = Duration.zero;
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_readerPositionPrefsKey);
      if (saved != null) {
        final parts = saved.split(':');
        if (parts.length == 2) {
          final v = int.tryParse(parts[0]);
          final ms = int.tryParse(parts[1]);
          if (v != null && ms != null) {
            _currentVerseNumber = v.clamp(1, widget.verses.length);
            _pendingStartPosition =
                Duration(milliseconds: ms.clamp(0, 36000000));
            return;
          }
        }
      }

      final lastVerse = prefs.getInt(_surahLastVersePrefsKey);
      if (lastVerse != null) {
        _currentVerseNumber = lastVerse.clamp(1, widget.verses.length);
        _pendingStartPosition = Duration.zero;
      }
    } catch (_) {}
  }

  Future<void> _savePlaybackPosition({
    int? verseNumber,
    Duration? position,
  }) async {
    if (_isPreparingAudio) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final v =
          (verseNumber ?? _currentVerseNumber).clamp(1, widget.verses.length);
      final ms = (position ?? _position).inMilliseconds.clamp(0, 36000000);
      await prefs.setString(_readerPositionPrefsKey, '$v:$ms');
      await prefs.setInt(_surahLastVersePrefsKey, v);
    } catch (_) {}
  }

  void _setupAudioListeners() {
    for (final player in [_playerA, _playerB]) {
      _subscriptions.add(
        player.onPlayerStateChanged.listen((state) {
          if (!mounted || _isDisposed || player != _activePlayer) return;
          final playing = state == PlayerState.playing;
          setState(() {
            _isPlaying = playing;
          });

          if (playing) {
            if (!_discController.isAnimating) {
              _discController.repeat();
            }
            try {
              WakelockPlus.enable();
            } catch (_) {}
          } else {
            _discController.stop();
            try {
              WakelockPlus.disable();
            } catch (_) {}
          }
        }),
      );

      _subscriptions.add(
        player.onDurationChanged.listen((duration) {
          if (!mounted || _isDisposed) return;
          if (player == _activePlayer) {
            setState(() {
              _duration = duration;
              final known = _verseDurations[_currentVerseNumber];
              if (duration > Duration.zero &&
                  (known == null ||
                      known == Duration.zero ||
                      (known - duration).abs().inMilliseconds > 300)) {
                _verseDurations[_currentVerseNumber] = duration;
                _rebuildTimelineOffsets();
              }
            });
          } else if (player == _standbyPlayer) {
            _preloadedDuration = duration;
          }
        }),
      );

      _subscriptions.add(
        player.onPositionChanged.listen((position) {
          if (!mounted ||
              _isDisposed ||
              _isSeeking ||
              player != _activePlayer) {
            return;
          }
          setState(() => _position = position);
          if ((position - _lastPeriodicSavedPosition).abs().inSeconds >= 2) {
            _lastPeriodicSavedPosition = position;
            unawaited(_savePlaybackPosition(position: position));
          }
        }),
      );

      _subscriptions.add(
        player.onPlayerComplete.listen((_) {
          if (!mounted || _isDisposed || player != _activePlayer) return;
          _handleVerseCompleted();
        }),
      );
    }
  }

  Future<void> _prepareAllSurahVerses() async {
    _downloadCancelToken = CancelToken();
    setState(() {
      _isPreparingAudio = true;
      _loadErrorMessage = null;
      _downloadedCount = 0;
    });

    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory(
        '${tempDir.path}/verse_audio_cache/${widget.readerKey}/${widget.surahId}',
      );
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }

      final total = widget.verses.length;
      final pendingVerses = <int>[];

      for (int verseNumber = 1; verseNumber <= total; verseNumber++) {
        final filePath = '${cacheDir.path}/$verseNumber.mp3';
        final file = File(filePath);
        _verseFilePaths[verseNumber] = filePath;

        if (await file.exists() && await file.length() > 0) {
          _verseDurations[verseNumber] =
              await Mp3DurationHelper.measureFile(filePath);
          _downloadedCount++;
        } else {
          pendingVerses.add(verseNumber);
        }
      }

      if (!mounted || _isDisposed) return;
      setState(() {});

      if (pendingVerses.isNotEmpty) {
        int nextQueueIndex = 0;
        const int maxConcurrency = 8;
        final workerCount = pendingVerses.length < maxConcurrency
            ? pendingVerses.length
            : maxConcurrency;

        Future<void> runWorker() async {
          while (true) {
            if (_downloadCancelToken.isCancelled || _isDisposed) return;
            if (nextQueueIndex >= pendingVerses.length) return;
            final verseNumber = pendingVerses[nextQueueIndex++];
            final targetPath = _verseFilePaths[verseNumber]!;
            await _downloadVerseWithRetry(
              verseNumber: verseNumber,
              targetPath: targetPath,
            );
            final measured = await Mp3DurationHelper.measureFile(targetPath);
            if (!mounted || _isDisposed || _downloadCancelToken.isCancelled) {
              return;
            }
            _verseDurations[verseNumber] = measured;
            setState(() {
              _downloadedCount++;
            });
          }
        }

        await Future.wait(List.generate(workerCount, (_) => runWorker()));
      }

      if (!mounted || _isDisposed || _downloadCancelToken.isCancelled) return;

      _rebuildTimelineOffsets();
      await _loadSavedPlaybackPosition();
      if (!mounted || _isDisposed || _downloadCancelToken.isCancelled) return;

      final currentDur = _verseDurations[_currentVerseNumber] ?? Duration.zero;
      Duration startPos = _pendingStartPosition;
      if (currentDur > Duration.zero &&
          startPos >= currentDur - const Duration(milliseconds: 300)) {
        startPos = Duration.zero;
      }

      setState(() {
        _isPreparingAudio = false;
      });

      await _playVerseFromStart(_currentVerseNumber, startPosition: startPos);
    } catch (e) {
      if (!mounted || _isDisposed || _downloadCancelToken.isCancelled) return;
      setState(() {
        _isPreparingAudio = false;
        _loadErrorMessage = isEnglish
            ? 'Unable to load Surah audio. Please check your internet connection.'
            : 'تعذر تحميل صوت السورة. يرجى التحقق من الاتصال بالإنترنت.';
      });
    }
  }

  Future<void> _downloadVerseWithRetry({
    required int verseNumber,
    required String targetPath,
  }) async {
    final globalVerseNumber = widget.firstGlobalVerseNumber + verseNumber - 1;
    final url =
        'https://cdn.islamic.network/quran/audio/${widget.bitrate}/${widget.edition}/$globalVerseNumber.mp3';
    final partPath = '$targetPath.part';

    const maxAttempts = 3;
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        final partFile = File(partPath);
        if (await partFile.exists()) {
          await partFile.delete();
        }
        await _dio.download(
          url,
          partPath,
          cancelToken: _downloadCancelToken,
        );
        final downloadedFile = File(partPath);
        if (await downloadedFile.exists() &&
            await downloadedFile.length() > 0) {
          final targetFile = File(targetPath);
          if (await targetFile.exists()) {
            await targetFile.delete();
          }
          await downloadedFile.rename(targetPath);
          return;
        }
        throw Exception('Empty audio file for verse $verseNumber');
      } catch (e) {
        if (_downloadCancelToken.isCancelled || attempt == maxAttempts) {
          rethrow;
        }
        await Future.delayed(Duration(milliseconds: 250 * attempt));
      }
    }
  }

  int? _nextVerseNumberAfter(int verseNumber) {
    if (_repeatMode == _RepeatMode.verse) {
      return verseNumber;
    }
    if (verseNumber < widget.verses.length) {
      return verseNumber + 1;
    }
    if (_repeatMode == _RepeatMode.surah) {
      return 1;
    }
    return null;
  }

  void _rebuildTimelineOffsets() {
    Duration running = Duration.zero;
    _verseStartOffsets.clear();
    for (int v = 1; v <= widget.verses.length; v++) {
      _verseStartOffsets[v] = running;
      running += _verseDurations[v] ?? Duration.zero;
    }
    _totalSurahDuration = running;
  }

  Future<void> _playVerseFromStart(
    int verseNumber, {
    Duration? startPosition,
  }) async {
    final filePath = _verseFilePaths[verseNumber];
    if (filePath == null) return;

    final requestId = ++_playRequestId;
    _preloadedVerseNumber = null;
    _preloadedReady = false;
    _preloadedDuration = Duration.zero;

    await _playerA.stop();
    await _playerB.stop();
    if (!mounted || _isDisposed || requestId != _playRequestId) return;

    _activePlayer = _playerA;
    _standbyPlayer = _playerB;

    final initialPos = startPosition ?? Duration.zero;
    _lastPeriodicSavedPosition = initialPos;
    setState(() {
      _currentVerseNumber = verseNumber;
      _position = initialPos;
      _duration = _verseDurations[verseNumber] ?? Duration.zero;
      _completedAtEnd = false;
    });

    unawaited(
      _savePlaybackPosition(verseNumber: verseNumber, position: initialPos),
    );

    await _activePlayer.play(
      DeviceFileSource(filePath),
      position: initialPos > Duration.zero ? initialPos : null,
    );
    if (!mounted || _isDisposed || requestId != _playRequestId) return;

    unawaited(_preloadNextVerse(verseNumber, requestId));
  }

  Future<void> _seekToSurahSeconds(double targetSeconds) async {
    if (_totalSurahDuration <= Duration.zero) return;
    final targetMs = (targetSeconds * 1000)
        .round()
        .clamp(0, _totalSurahDuration.inMilliseconds);
    final targetDuration = Duration(milliseconds: targetMs);

    int targetVerse = 1;
    for (int v = 1; v <= widget.verses.length; v++) {
      final start = _verseStartOffsets[v] ?? Duration.zero;
      if (start <= targetDuration) {
        targetVerse = v;
      } else {
        break;
      }
    }

    final verseStart = _verseStartOffsets[targetVerse] ?? Duration.zero;
    final verseDur = _verseDurations[targetVerse] ?? Duration.zero;
    Duration offsetInVerse = targetDuration - verseStart;
    if (offsetInVerse.isNegative) offsetInVerse = Duration.zero;
    if (verseDur > Duration.zero && offsetInVerse > verseDur) {
      offsetInVerse = verseDur;
    }

    if (targetVerse == _currentVerseNumber) {
      await _activePlayer.seek(offsetInVerse);
      if (!mounted) return;
      _lastPeriodicSavedPosition = offsetInVerse;
      setState(() {
        _isSeeking = false;
        _position = offsetInVerse;
      });
      unawaited(
        _savePlaybackPosition(
          verseNumber: targetVerse,
          position: offsetInVerse,
        ),
      );
    } else {
      if (mounted) {
        setState(() {
          _isSeeking = false;
        });
      }
      await _playVerseFromStart(targetVerse, startPosition: offsetInVerse);
    }
  }

  Future<void> _preloadNextVerse(int currentVerse, int requestId) async {
    final nextVerse = _nextVerseNumberAfter(currentVerse);
    if (nextVerse == null) {
      _preloadedVerseNumber = null;
      _preloadedReady = false;
      _preloadedDuration = Duration.zero;
      return;
    }

    final nextPath = _verseFilePaths[nextVerse];
    if (nextPath == null) return;

    _preloadedVerseNumber = nextVerse;
    _preloadedReady = false;
    _preloadedDuration = Duration.zero;

    try {
      await _standbyPlayer.stop();
      if (!mounted || _isDisposed || requestId != _playRequestId) return;
      await _standbyPlayer.setSource(DeviceFileSource(nextPath));
      if (!mounted || _isDisposed || requestId != _playRequestId) return;
      if (_preloadedVerseNumber == nextVerse) {
        _preloadedReady = true;
      }
    } catch (_) {
      if (_preloadedVerseNumber == nextVerse) {
        _preloadedReady = false;
      }
    }
  }

  Future<void> _handleVerseCompleted() async {
    final completedDuration = _duration > Duration.zero
        ? _duration
        : (_verseDurations[_currentVerseNumber] ?? Duration.zero);
    if (_stopAfterCurrentVerse ||
        (_currentVerseNumber == widget.verses.length &&
            _repeatMode != _RepeatMode.surah)) {
      await _activePlayer.stop();
      if (!mounted || _isDisposed) return;
      _lastPeriodicSavedPosition = completedDuration;
      setState(() {
        _isPlaying = false;
        _position = completedDuration;
        _duration = completedDuration;
        _completedAtEnd = true;
      });
      _discController.stop();
      unawaited(
        _savePlaybackPosition(
          verseNumber: _currentVerseNumber,
          position: completedDuration,
        ),
      );
      return;
    }

    final nextVerse = _nextVerseNumberAfter(_currentVerseNumber);
    if (nextVerse == null) {
      return;
    }

    if (_preloadedVerseNumber == nextVerse && _preloadedReady) {
      final requestId = ++_playRequestId;
      final previousActive = _activePlayer;
      _activePlayer = _standbyPlayer;
      _standbyPlayer = previousActive;

      final nextDuration = _preloadedDuration;
      _preloadedVerseNumber = null;
      _preloadedReady = false;
      _preloadedDuration = Duration.zero;
      _lastPeriodicSavedPosition = Duration.zero;

      setState(() {
        _currentVerseNumber = nextVerse;
        _position = Duration.zero;
        _duration = nextDuration;
      });

      unawaited(
        _savePlaybackPosition(verseNumber: nextVerse, position: Duration.zero),
      );

      try {
        await _activePlayer.resume();
      } catch (_) {
        final fallbackPath = _verseFilePaths[nextVerse];
        if (fallbackPath != null) {
          await _activePlayer.play(DeviceFileSource(fallbackPath));
        }
      }
      if (!mounted || _isDisposed || requestId != _playRequestId) return;

      unawaited(_preloadNextVerse(nextVerse, requestId));
      return;
    }

    await _playVerseFromStart(nextVerse);
  }

  Future<void> _togglePlayPause() async {
    if (_isPreparingAudio || _loadErrorMessage != null) return;
    if (_isPlaying) {
      await _activePlayer.pause();
      await _savePlaybackPosition();
    } else if (_completedAtEnd ||
        (!_stopAfterCurrentVerse &&
            _currentVerseNumber == widget.verses.length &&
            _duration > Duration.zero &&
            _position >= _duration - const Duration(milliseconds: 500))) {
      await _playVerseFromStart(
        _stopAfterCurrentVerse ? _currentVerseNumber : 1,
      );
    } else if (_duration > Duration.zero && _position > Duration.zero) {
      await _activePlayer.resume();
    } else {
      await _playVerseFromStart(_currentVerseNumber);
    }
  }

  Future<void> _playNextVerse() async {
    if (_currentVerseNumber >= widget.verses.length) return;
    await _playVerseFromStart(_currentVerseNumber + 1);
  }

  Future<void> _playPreviousVerse() async {
    if (_currentVerseNumber <= 1) return;
    await _playVerseFromStart(_currentVerseNumber - 1);
  }

  void _cycleRepeatMode() {
    setState(() {
      switch (_repeatMode) {
        case _RepeatMode.none:
          _repeatMode = _RepeatMode.verse;
          break;
        case _RepeatMode.verse:
          _repeatMode = _RepeatMode.surah;
          break;
        case _RepeatMode.surah:
          _repeatMode = _RepeatMode.none;
          break;
      }
    });
    if (!_isPreparingAudio && _loadErrorMessage == null) {
      unawaited(_preloadNextVerse(_currentVerseNumber, _playRequestId));
    }
  }

  Future<void> _closePlayer() async {
    _playRequestId++;
    if (!_downloadCancelToken.isCancelled) {
      _downloadCancelToken.cancel();
    }
    await _savePlaybackPosition();
    await _playerA.stop();
    await _playerB.stop();
    if (mounted) {
      Navigator.of(context).pop(_currentVerseNumber);
    }
  }

  int _mushafPageForVerse(int surahId, int verseNumber) {
    int page = 1;
    for (int p = 1; p < mushafPageStarts.length; p++) {
      final start = mushafPageStarts[p];
      if (start.length < 2) continue;
      final sId = start[0];
      final vNum = start[1];
      if (sId < surahId || (sId == surahId && vNum <= verseNumber)) {
        page = p;
      } else {
        break;
      }
    }
    return page;
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 359999);
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  PreferredSizeWidget _buildAppBar() {
    final surahIdLabel = isEnglish
        ? widget.surahId.toString()
        : Globals.toArabicNumber(widget.surahId.toString());

    return PreferredSize(
      preferredSize: const Size.fromHeight(72),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: AppBar(
          toolbarHeight: 72,
          backgroundColor: primaryColor,
          elevation: 0,
          automaticallyImplyLeading: false,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            tooltip: isEnglish ? 'Back' : 'رجوع',
            onPressed: _closePlayer,
          ),
          title: Text(
            isEnglish ? widget.surahName : widget.arabicName,
            style: GoogleFonts.getFont(
              fontFamily,
              fontWeight: FontWeight.bold,
              fontSize: 21,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _playRequestId++;
    if (!_downloadCancelToken.isCancelled) {
      _downloadCancelToken.cancel();
    }
    _dio.close(force: true);
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _discController.dispose();
    _playerA.dispose();
    _playerB.dispose();
    try {
      WakelockPlus.disable();
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final direction = isEnglish ? TextDirection.ltr : TextDirection.rtl;
    final totalVerses = widget.verses.length;
    final surahTitle = isEnglish
        ? '${widget.surahName} (1 - $totalVerses)'
        : 'سورة ${widget.arabicName} (${Globals.toArabicNumber('1')} - ${Globals.toArabicNumber(totalVerses.toString())})';
    final readerName = isEnglish ? widget.readerNameEn : widget.readerNameAr;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _closePlayer();
        }
      },
      child: Directionality(
        textDirection: direction,
        child: Scaffold(
          backgroundColor: const Color(0xFFF8F5EF),
          appBar: _buildAppBar(),
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/background.jpg'),
                fit: BoxFit.cover,
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F5EF).withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: primaryColor.withValues(alpha: 0.14),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                        BoxShadow(
                          color: primaryColor.withValues(alpha: 0.08),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: _isPreparingAudio
                        ? _buildPreparingView(
                            surahTitle, readerName, totalVerses)
                        : _loadErrorMessage != null
                            ? _buildErrorView(surahTitle, readerName)
                            : _buildPlayerContent(
                                surahTitle, readerName, totalVerses),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreparingView(
      String surahTitle, String readerName, int totalVerses) {
    final progress = totalVerses > 0
        ? (_downloadedCount / totalVerses).clamp(0.0, 1.0)
        : 0.0;
    final percent = (progress * 100).round();
    final progressLabel = isEnglish
        ? 'Loading verses audio... $_downloadedCount / $totalVerses ($percent%)'
        : 'جاري تحميل آيات السورة... ${Globals.toArabicNumber(_downloadedCount.toString())} / ${Globals.toArabicNumber(totalVerses.toString())} (${Globals.toArabicNumber(percent.toString())}%)';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpinningDisc(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surahTitle,
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    readerName,
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: primaryColor,
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _buildHeaderIconButton(
              icon: Icons.close_rounded,
              tooltip: isEnglish ? 'Cancel' : 'إلغاء',
              onPressed: _closePlayer,
            ),
          ],
        ),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: primaryColor.withValues(alpha: 0.18),
              width: 1.2,
            ),
          ),
          child: Column(
            children: [
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                progressLabel,
                textAlign: TextAlign.center,
                style: GoogleFonts.getFont(
                  fontFamily,
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: primaryColor.withValues(alpha: 0.14),
                  valueColor: const AlwaysStoppedAnimation<Color>(primaryColor),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isEnglish
                    ? 'Preparing seamless playback for the whole Surah'
                    : 'يتم تجهيز السورة كاملة للتشغيل المتصل بدون تقطيع',
                textAlign: TextAlign.center,
                style: GoogleFonts.getFont(
                  fontFamily,
                  color: secondaryTextColor,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView(String surahTitle, String readerName) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$surahTitle • $readerName',
                style: GoogleFonts.getFont(
                  fontFamily,
                  color: textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _buildHeaderIconButton(
              icon: Icons.close_rounded,
              tooltip: isEnglish ? 'Close' : 'إغلاق',
              onPressed: _closePlayer,
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Icon(Icons.wifi_off_rounded, color: primaryColor, size: 44),
        const SizedBox(height: 12),
        Text(
          _loadErrorMessage ?? '',
          textAlign: TextAlign.center,
          style: GoogleFonts.getFont(
            fontFamily,
            color: textColor,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: ElevatedButton.icon(
            onPressed: _prepareAllSurahVerses,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(
              isEnglish ? 'Retry' : 'إعادة المحاولة',
              style: GoogleFonts.getFont(
                fontFamily,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerContent(
      String surahTitle, String readerName, int totalVerses) {
    final currentVerse = widget.verses[_currentVerseNumber - 1];
    final currentPage =
        _mushafPageForVerse(widget.surahId, _currentVerseNumber);

    final verseChipLabel = isEnglish
        ? 'Verse: $_currentVerseNumber / $totalVerses'
        : 'الآية: ${Globals.toArabicNumber(_currentVerseNumber.toString())} / ${Globals.toArabicNumber(totalVerses.toString())}';
    final pageChipLabel = isEnglish
        ? 'Page: $currentPage'
        : 'الصفحة: ${Globals.toArabicNumber(currentPage.toString())}';
    final verseNumberArabic =
        Globals.toArabicNumber(_currentVerseNumber.toString());

    final verseStart = _verseStartOffsets[_currentVerseNumber] ?? Duration.zero;
    final verseDur = _verseDurations[_currentVerseNumber] ?? _duration;
    final clampedVersePos = (verseDur > Duration.zero && _position > verseDur)
        ? verseDur
        : _position;
    final overallPosition = verseStart + clampedVersePos;
    final totalDuration =
        _totalSurahDuration > Duration.zero ? _totalSurahDuration : _duration;

    final maxSeconds = totalDuration.inMilliseconds > 0
        ? totalDuration.inMilliseconds / 1000.0
        : 1.0;
    final currentSeconds = _isSeeking
        ? _seekPreviewSeconds.clamp(0.0, maxSeconds)
        : (overallPosition.inMilliseconds / 1000.0).clamp(0.0, maxSeconds);
    final remaining =
        totalDuration - Duration(milliseconds: (currentSeconds * 1000).round());
    final clampedRemaining = remaining.isNegative ? Duration.zero : remaining;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top drag pill matching the layout
        Center(
          child: Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Header: Disc + Surah/Reciter/Pills + Collapse/Close
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpinningDisc(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    surahTitle,
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: textColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    readerName,
                    style: GoogleFonts.getFont(
                      fontFamily,
                      color: primaryColor,
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildInfoPill(verseChipLabel),
                      _buildInfoPill(pageChipLabel),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeaderIconButton(
                  icon: Icons.keyboard_arrow_down_rounded,
                  tooltip: isEnglish ? 'Back' : 'رجوع',
                  onPressed: _closePlayer,
                ),
                const SizedBox(height: 8),
                _buildHeaderIconButton(
                  icon: Icons.close_rounded,
                  tooltip: isEnglish ? 'Close' : 'إغلاق',
                  onPressed: _closePlayer,
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Eye visibility toggle row (aligned on the action side)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              setState(() {
                _isVerseVisible = !_isVerseVisible;
              });
            },
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.7),
                border: Border.all(
                  color: primaryColor.withValues(alpha: 0.2),
                ),
              ),
              child: Icon(
                _isVerseVisible
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: primaryColor,
                size: 18,
              ),
            ),
          ),
        ),

        // Current verse display card
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          child: _isVerseVisible
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(
                      minHeight: 110,
                      maxHeight: 240,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 18,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: primaryColor.withValues(alpha: 0.2),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.08),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: SingleChildScrollView(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Directionality(
                            key: ValueKey(_currentVerseNumber),
                            textDirection: TextDirection.rtl,
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: currentVerse.textUthmani.trim(),
                                    style: GoogleFonts.scheherazadeNew(
                                      color: textColor,
                                      fontSize: 25,
                                      height: 1.9,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  TextSpan(
                                    text: ' ۝$verseNumberArabic ',
                                    style: TextStyle(
                                      fontFamily: 'Scheherazade New',
                                      color: primaryColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 26,
                                      shadows: [
                                        Shadow(
                                          color: primaryColor.withValues(
                                              alpha: 0.2),
                                          blurRadius: 2,
                                          offset: const Offset(1, 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),

        const SizedBox(height: 18),

        // Progress Slider
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 5,
            activeTrackColor: primaryColor,
            inactiveTrackColor: primaryColor.withValues(alpha: 0.16),
            thumbColor: primaryColor,
            overlayColor: primaryColor.withValues(alpha: 0.12),
            overlayShape: SliderComponentShape.noOverlay,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 6,
            ),
          ),
          child: Slider(
            value: currentSeconds,
            min: 0.0,
            max: maxSeconds,
            onChangeStart: totalDuration.inMilliseconds > 0
                ? (value) {
                    setState(() {
                      _isSeeking = true;
                      _seekPreviewSeconds = value;
                    });
                  }
                : null,
            onChanged: totalDuration.inMilliseconds > 0
                ? (value) {
                    setState(() {
                      _seekPreviewSeconds = value;
                    });
                  }
                : null,
            onChangeEnd: totalDuration.inMilliseconds > 0
                ? (value) => _seekToSurahSeconds(value)
                : null,
          ),
        ),

        const SizedBox(height: 6),

        // Elapsed & remaining time labels
        Directionality(
          textDirection: TextDirection.ltr,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(
                    Duration(seconds: currentSeconds.round()),
                  ),
                  style: GoogleFonts.getFont(
                    fontFamily,
                    color: secondaryTextColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '-${_formatDuration(clampedRemaining)}',
                  style: GoogleFonts.getFont(
                    fontFamily,
                    color: secondaryTextColor,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Bottom playback controls row matching the reference layout
        _buildControlsRow(totalVerses),
      ],
    );
  }

  Widget _buildSpinningDisc() {
    return RotationTransition(
      turns: _discController,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [
              Color(0xFF5A0000),
              primaryColor,
              Color(0xFF420000),
            ],
          ),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.85),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: primaryColor.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFF8F5EF),
              border: Border.all(
                color: accentColor,
                width: 1.5,
              ),
            ),
            child: const Icon(
              Icons.menu_book_rounded,
              color: primaryColor,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.18),
        ),
      ),
      child: Text(
        text,
        style: GoogleFonts.getFont(
          fontFamily,
          color: textColor,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onPressed,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: primaryColor.withValues(alpha: 0.08),
          ),
          child: Icon(
            icon,
            color: primaryColor,
            size: 20,
          ),
        ),
      ),
    );
  }

  Widget _buildControlsRow(int totalVerses) {
    final canGoPrev = _currentVerseNumber > 1;
    final canGoNext = _currentVerseNumber < totalVerses;
    final repeatActive = _repeatMode != _RepeatMode.none;
    final repeatIcon = _repeatMode == _RepeatMode.verse
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;
    final repeatTooltip = _repeatMode == _RepeatMode.none
        ? (isEnglish ? 'Repeat off' : 'التكرار متوقف')
        : _repeatMode == _RepeatMode.verse
            ? (isEnglish ? 'Repeat verse' : 'تكرار الآية')
            : (isEnglish ? 'Repeat surah' : 'تكرار السورة');

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildCircleControlButton(
          icon: repeatIcon,
          tooltip: repeatTooltip,
          isActive: repeatActive,
          onPressed: _cycleRepeatMode,
        ),
        const SizedBox(width: 14),

        // Previous verse
        _buildCircleControlButton(
          icon: isEnglish
              ? Icons.fast_rewind_rounded
              : Icons.fast_forward_rounded,
          tooltip: isEnglish ? 'Previous verse' : 'الآية السابقة',
          enabled: canGoPrev,
          onPressed: canGoPrev ? _playPreviousVerse : null,
        ),
        const SizedBox(width: 18),

        // Play / Pause main button
        InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: _togglePlayPause,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primaryColor,
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 34,
              ),
            ),
          ),
        ),
        const SizedBox(width: 18),

        // Next verse
        _buildCircleControlButton(
          icon: isEnglish
              ? Icons.fast_forward_rounded
              : Icons.fast_rewind_rounded,
          tooltip: isEnglish ? 'Next verse' : 'الآية التالية',
          enabled: canGoNext,
          onPressed: canGoNext ? _playNextVerse : null,
        ),
      ],
    );
  }

  Widget _buildCircleControlButton({
    required IconData icon,
    required String tooltip,
    bool isActive = false,
    bool enabled = true,
    VoidCallback? onPressed,
  }) {
    final fgColor = !enabled
        ? secondaryTextColor.withValues(alpha: 0.35)
        : (isActive ? primaryColor : textColor);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: enabled ? onPressed : null,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive
                ? primaryColor.withValues(alpha: 0.12)
                : Colors.white.withValues(alpha: 0.85),
            border: Border.all(
              color: isActive
                  ? primaryColor.withValues(alpha: 0.5)
                  : primaryColor.withValues(alpha: 0.18),
            ),
          ),
          child: Icon(
            icon,
            color: fgColor,
            size: 22,
          ),
        ),
      ),
    );
  }
}
