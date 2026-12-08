import 'package:speech_to_text/speech_to_text.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'dart:convert';

/// Result for a single verified verse during continuous recitation.
class VerifiedVerseMatch {
  final int verseIndex;
  final bool isCorrect;
  final double similarity;

  const VerifiedVerseMatch({
    required this.verseIndex,
    required this.isCorrect,
    required this.similarity,
  });
}

/// Output of evaluating the current continuous speech stream.
class ContinuousRecitationResult {
  final List<VerifiedVerseMatch> verifiedVerses;
  final int nextVerseIndex;
  final int consumedWords;

  const ContinuousRecitationResult({
    required this.verifiedVerses,
    required this.nextVerseIndex,
    required this.consumedWords,
  });
}

/// Service for Quran verse memorization with speech recognition
class MemorizationService {
  static SpeechToText? _speechToText;
  static bool _isInitialized = false;
  static bool _isListening = false;
  static bool _isStarting = false;
  static bool _suppressStatusEvents = false;
  static Function(String)? onStatusChanged;
  static Function(dynamic)? onErrorOccurred;
  static Function(double)? onSoundLevelChanged; // For audio visualization
  static const MethodChannel _audioControlChannel = MethodChannel('com.youssef.islamic_app/audio_control');

  /// Mute system beep sounds when recognizer starts/stops
  static Future<void> muteSystemBeep() async {
    try {
      await _audioControlChannel.invokeMethod('muteRecognizerSound');
      print('[MemorizationService] System recognizer sound muted');
    } catch (e) {
      print('[MemorizationService] Error muting sound: $e');
    }
  }

  /// Unmute system beep sounds
  static Future<void> unmuteSystemBeep() async {
    try {
      await _audioControlChannel.invokeMethod('unmuteRecognizerSound');
      print('[MemorizationService] System recognizer sound unmuted');
    } catch (e) {
      print('[MemorizationService] Error unmuting sound: $e');
    }
  }

  /// Initialize speech recognition
  static Future<bool> initialize() async {
    if (_isInitialized) return true;

    try {
      _speechToText = SpeechToText();
      final available = await _speechToText!.initialize(
        onError: (error) {
          print('[MemorizationService] Speech recognition error: $error');
          if (!_suppressStatusEvents) {
            onErrorOccurred?.call(error);
          }
        },
        onStatus: (status) {
          print('[MemorizationService] Speech status: $status (suppressed: $_suppressStatusEvents)');
          if (status == 'done' || status == 'notListening') {
            _isListening = false;
          } else if (status == 'listening') {
            _isListening = true;
          }
          if (!_suppressStatusEvents) {
            onStatusChanged?.call(status);
          }
        },
      );

      if (available) {
        _isInitialized = true;
        print('[MemorizationService] Initialized successfully');
        return true;
      } else {
        print('[MemorizationService] Speech recognition not available');
        return false;
      }
    } catch (e) {
      print('[MemorizationService] Initialization error: $e');
      return false;
    }
  }

  /// Check if speech recognition is available
  static bool get isAvailable => _isInitialized && _speechToText != null;

  /// Check if currently listening
  static bool get isListening => _isListening;

  /// Start listening for speech
  static Future<bool> startListening({
    required Function(String text, bool isFinal) onResult,
    required Function() onListeningStart,
    Function(String)? onError,
  }) async {
    if (!_isInitialized) {
      final initialized = await initialize();
      if (!initialized) return false;
    }

    if (_isStarting) {
      print('[MemorizationService] Already starting, skipping duplicate call');
      return false;
    }
    _isStarting = true;

    try {
      // If already listening, stop first without triggering status listeners
      if (_speechToText != null && _speechToText!.isListening) {
        _suppressStatusEvents = true;
        await _speechToText!.stop();
        _isListening = false;
        await Future.delayed(const Duration(milliseconds: 150));
      }

      _suppressStatusEvents = false;

      await _speechToText!.listen(
        onResult: (result) {
          final recognizedText = result.recognizedWords;
          print('[MemorizationService] Recognized: $recognizedText (final: ${result.finalResult})');
          onResult(recognizedText, result.finalResult);
        },
        onSoundLevelChange: (level) {
          // Sound level ranges from -2.0 to 10.0 (roughly)
          // Normalize to 0.0 - 1.0 for visualization
          final normalizedLevel = ((level + 2.0) / 12.0).clamp(0.0, 1.0);
          onSoundLevelChanged?.call(normalizedLevel);
        },
        listenFor: const Duration(hours: 1),
        pauseFor: const Duration(seconds: 30),
        partialResults: true,
        localeId: 'ar-SA', // Arabic Saudi Arabia
        cancelOnError: false,
        listenMode: ListenMode.dictation,
      );

      _isListening = true;
      _isStarting = false;
      onListeningStart();
      print('[MemorizationService] Started listening successfully');
      return true;
    } catch (e) {
      print('[MemorizationService] Error starting listening: $e');
      _isListening = false;
      _isStarting = false;
      onError?.call(e.toString());
      return false;
    }
  }

  /// Stop listening
  static Future<void> stopListening() async {
    _suppressStatusEvents = true;
    _isStarting = false;
    if (_speechToText != null) {
      try {
        if (_speechToText!.isListening) {
          await _speechToText!.stop();
        }
      } catch (e) {
        print('[MemorizationService] Error stopping: $e');
      }
      _isListening = false;
      print('[MemorizationService] Stopped listening (suppressed)');
    }
    // Re-enable status events after native teardown completes
    Future.delayed(const Duration(milliseconds: 300), () {
      _suppressStatusEvents = false;
    });
  }

  /// Special mappings for Quranic abbreviations and letter names
  static const Map<String, List<String>> _quranAbbreviations = {
    'الم': ['الف لام ميم', 'ا ل م', 'الم', 'الميم', 'الها', 'الميم', 'الف', 'لام', 'ميم'],
    'حم': ['ح م', 'حم', 'حا ميم', 'الحاء الميم', 'حا', 'ميم'],
    'يس': ['ي س', 'يس', 'يا سين', 'يا', 'سين'],
    'طسم': ['ط س م', 'طسم', 'طا سين ميم', 'طا', 'سين', 'ميم'],
    'حم عسق': ['حم عسق', 'ح م ع س ق', 'حا ميم عين سين قاف'],
    'المص': ['المص', 'ا ل م ص', 'الف لام ميم صاد', 'الميم الصاد'],
    'الر': ['الر', 'ا ل ر', 'الف لام را', 'الف لام راء'],
    'المر': ['المر', 'ا ل م ر', 'الف لام ميم را', 'الف لام ميم راء'],
    'طه': ['طه', 'ط ه', 'طا ها', 'طا هاء'],
    'طس': ['ط س', 'طس', 'طا سين', 'طا', 'سين'],
    'طس م': ['ط س م', 'طس م', 'طا سين ميم'],
    'كهيعص': ['ك ه ي ع ص', 'كهيعص', 'كاف هاء يا عين صاد'],
    'ص': ['ص', 'صاد', 'الصاد'],
    'ق': ['ق', 'قاف', 'القاف'],
    'ن': ['ن', 'نون', 'النون'],
    'ط': ['ط', 'طا', 'الطا'],
    'س': ['س', 'سين', 'السين'],
    'ح': ['ح', 'حا', 'الحاء'],
    'م': ['م', 'ميم', 'الميم'],
  };

  /// Normalize and split Arabic text into words for matching.
  static List<String> normalizeAndSplitWords(String text) {
    final clean = _normalizeArabicText(text);
    return clean.split(' ').where((w) => w.isNotEmpty).toList();
  }

  /// Evaluate spoken words continuously across consecutive verses without
  /// stopping between verses.
  static ContinuousRecitationResult evaluateContinuousRecitation({
    required List<List<String>> verseWordsList,
    required int startIndex,
    required List<String> allSpokenWords,
    required int processedWordCount,
    required bool flushCurrent,
    required bool allowSkipLeadingIntro,
    required int surahId,
  }) {
    final verified = <VerifiedVerseMatch>[];
    int idx = startIndex;
    int cursor = processedWordCount;

    if (idx >= verseWordsList.length || cursor >= allSpokenWords.length) {
      return ContinuousRecitationResult(
        verifiedVerses: verified,
        nextVerseIndex: idx,
        consumedWords: cursor,
      );
    }

    // Optionally skip leading Isti'adha (and Basmala before non-Fatihah/Tawbah verse 1)
    if (allowSkipLeadingIntro && cursor == 0) {
      cursor = _skipLeadingIntro(
        allSpokenWords: allSpokenWords,
        cursor: cursor,
        currentVerseWords: verseWordsList[idx],
        surahId: surahId,
      );
    }

    while (idx < verseWordsList.length && cursor < allSpokenWords.length) {
      final origWords = verseWordsList[idx];
      if (origWords.isEmpty) {
        idx++;
        continue;
      }

      final remainingCount = allSpokenWords.length - cursor;
      final remaining = allSpokenWords.sublist(cursor);

      // 1. Try matching the current expected verse at the front of remaining words
      final currentMatch = _matchVersePrefix(
        origWords: origWords,
        remaining: remaining,
        flushCurrent: flushCurrent,
      );

      if (currentMatch != null) {
        verified.add(VerifiedVerseMatch(
          verseIndex: idx,
          isCorrect: true,
          similarity: currentMatch.score,
        ));
        cursor += currentMatch.consumed;
        idx++;
        continue;
      }

      // 2. Look ahead to detect if the user got current verse wrong (or skipped it)
      //    and has already moved on to one of the next verses.
      final lookahead = _findLookaheadMatch(
        verseWordsList: verseWordsList,
        currentIdx: idx,
        remaining: remaining,
        flushCurrent: flushCurrent,
      );

      if (lookahead != null) {
        for (int wrongIdx = idx; wrongIdx < lookahead.verseIndex; wrongIdx++) {
          verified.add(VerifiedVerseMatch(
            verseIndex: wrongIdx,
            isCorrect: false,
            similarity: 0.0,
          ));
        }
        cursor += lookahead.offsetInRemaining;
        idx = lookahead.verseIndex;
        // Next loop iteration will match lookahead.verseIndex directly at cursor
        continue;
      }

      // 3. No match for current verse and no lookahead match yet.
      final origLen = origWords.length;
      if (flushCurrent) {
        // Utterance ended or paused: finalize current verse as incorrect and advance
        final double score = _scoreOrderedSlice(origWords, remaining);
        final bool isCorrect = score >= 65.0;
        verified.add(VerifiedVerseMatch(
          verseIndex: idx,
          isCorrect: isCorrect,
          similarity: score,
        ));
        final int consume = remainingCount < origLen ? remainingCount : origLen;
        cursor += consume;
        idx++;
        continue;
      }

      // Even while actively speaking, if the user has spoken well past the current
      // verse length without matching it or lookahead, mark current wrong and move on.
      final int maxOverflowLen =
          _containsAbbreviation(origWords) ? origLen + 7 : origLen + 5;
      if (remainingCount >= maxOverflowLen) {
        verified.add(VerifiedVerseMatch(
          verseIndex: idx,
          isCorrect: false,
          similarity: 0.0,
        ));
        cursor += origLen;
        idx++;
        continue;
      }

      // Still mid-verse; wait for more spoken words.
      break;
    }

    return ContinuousRecitationResult(
      verifiedVerses: verified,
      nextVerseIndex: idx,
      consumedWords: cursor,
    );
  }

  static int _skipLeadingIntro({
    required List<String> allSpokenWords,
    required int cursor,
    required List<String> currentVerseWords,
    required int surahId,
  }) {
    int pos = cursor;
    const istiAdha = ['اعوذ', 'بالله', 'من', 'الشيطان', 'الرجيم'];
    if (allSpokenWords.length - pos >= istiAdha.length) {
      final slice = allSpokenWords.sublist(pos, pos + istiAdha.length);
      if (_scoreOrderedSlice(istiAdha, slice) >= 75.0) {
        pos += istiAdha.length;
      }
    }

    if (surahId != 1 && surahId != 9) {
      const basmala = ['بسم', 'الله', 'الرحمن', 'الرحيم'];
      final currentStartsWithBasmala = currentVerseWords.length >= 2 &&
          currentVerseWords[0] == 'بسم' &&
          currentVerseWords[1] == 'الله';
      if (!currentStartsWithBasmala &&
          allSpokenWords.length - pos >= basmala.length) {
        final slice = allSpokenWords.sublist(pos, pos + basmala.length);
        if (_scoreOrderedSlice(basmala, slice) >= 75.0) {
          pos += basmala.length;
        }
      }
    }
    return pos;
  }

  static bool _containsAbbreviation(List<String> origWords) {
    for (final w in origWords) {
      if (_quranAbbreviations.containsKey(w)) return true;
    }
    return false;
  }

  static ({int consumed, double score})? _matchVersePrefix({
    required List<String> origWords,
    required List<String> remaining,
    required bool flushCurrent,
  }) {
    final origLen = origWords.length;
    final hasAbbr = _containsAbbreviation(origWords);

    if (hasAbbr && origLen <= 2) {
      final abbrKey = origWords.join(' ');
      final variations = _quranAbbreviations[abbrKey] ??
          _quranAbbreviations[origWords.first];
      if (variations != null) {
        for (final variation in variations) {
          final varWords =
              variation.split(' ').where((w) => w.isNotEmpty).toList();
          if (remaining.length >= varWords.length) {
            final slice = remaining.sublist(0, varWords.length);
            if (_wordsMatch(slice, varWords)) {
              return (consumed: varWords.length, score: 100.0);
            }
          }
        }
      }
    }

    int minLen;
    if (flushCurrent) {
      minLen = origLen <= 2 ? 1 : (origLen - 2).clamp(1, origLen);
    } else {
      if (origLen <= 2) {
        minLen = origLen;
      } else if (origLen <= 4) {
        minLen = origLen - 1;
      } else {
        minLen = origLen - 2;
      }
    }

    if (remaining.length < minLen) return null;

    final int extraAllowance = hasAbbr ? 5 : (origLen >= 5 ? 3 : 2);
    final int maxLen = (origLen + extraAllowance).clamp(minLen, remaining.length);

    double bestScore = -1.0;
    int bestLen = minLen;

    for (int len = minLen; len <= maxLen; len++) {
      final slice = remaining.sublist(0, len);
      final score = _scoreOrderedSlice(origWords, slice);
      if (score > bestScore + 1.0) {
        bestScore = score;
        bestLen = len;
      }
    }

    if (bestScore >= 65.0) {
      return (consumed: bestLen, score: bestScore);
    }
    return null;
  }

  static ({int verseIndex, int offsetInRemaining})? _findLookaheadMatch({
    required List<List<String>> verseWordsList,
    required int currentIdx,
    required List<String> remaining,
    required bool flushCurrent,
  }) {
    if (currentIdx + 1 >= verseWordsList.length) return null;
    final currentLen = verseWordsList[currentIdx].length;
    final maxOffset = (currentLen + 3).clamp(0, remaining.length);
    final int candidateMax = currentIdx + 3;
    final int maxLookaheadIdx = candidateMax < verseWordsList.length
        ? candidateMax
        : verseWordsList.length - 1;

    for (int offset = 0; offset <= maxOffset; offset++) {
      if (offset >= remaining.length) break;
      final subRemaining = remaining.sublist(offset);

      for (int targetIdx = currentIdx + 1;
          targetIdx <= maxLookaheadIdx && targetIdx < verseWordsList.length;
          targetIdx++) {
        final targetWords = verseWordsList[targetIdx];
        if (targetWords.isEmpty) continue;

        final match = _matchVersePrefix(
          origWords: targetWords,
          remaining: subRemaining,
          flushCurrent: flushCurrent,
        );
        if (match == null) continue;

        final double minRequiredScore =
            targetWords.length <= 2 ? 85.0 : (offset == 0 ? 75.0 : 72.0);
        if (match.score >= minRequiredScore) {
          return (verseIndex: targetIdx, offsetInRemaining: offset);
        }
      }
    }
    return null;
  }

  /// Score a spoken slice against a verse without double-counting the same spoken word.
  static double _scoreOrderedSlice(
    List<String> originalWords,
    List<String> spokenWords,
  ) {
    if (originalWords.isEmpty || spokenWords.isEmpty) return 0.0;

    final abbreviationResult = _checkAbbreviationMatch(originalWords, spokenWords);
    if (abbreviationResult != null) return abbreviationResult;

    double totalSimilarity = 0.0;
    int matchedWords = 0;
    final usedSpokenIndices = <int>{};

    for (int i = 0; i < originalWords.length; i++) {
      final originalWord = originalWords[i];
      double bestMatch = 0.0;
      int bestIndex = -1;

      for (int j = 0; j < spokenWords.length; j++) {
        if (usedSpokenIndices.contains(j)) continue;
        final similarity = _calculateWordSimilarity(originalWord, spokenWords[j]);
        if (similarity > bestMatch) {
          bestMatch = similarity;
          bestIndex = j;
        }
      }

      if (bestIndex >= 0) {
        usedSpokenIndices.add(bestIndex);
        final positionBonus = _calculatePositionBonus(
          i,
          bestIndex,
          originalWords.length,
          spokenWords.length,
        );
        totalSimilarity += bestMatch * positionBonus;
        if (bestMatch >= 0.6) {
          matchedWords++;
        }
      }
    }

    final wordCountSimilarity = (matchedWords / originalWords.length) * 100;
    final charSimilarity = (totalSimilarity / originalWords.length) * 100;
    return ((wordCountSimilarity * 0.6) + (charSimilarity * 0.4)).clamp(0.0, 100.0);
  }

  /// Calculate similarity between two Arabic texts
  static double calculateSimilarity(String original, String spoken) {
    // Remove diacritics and normalize text
    final cleanOriginal = _normalizeArabicText(original);
    final cleanSpoken = _normalizeArabicText(spoken);

    print('[MemorizationService] Original: $original');
    print('[MemorizationService] Clean Original: $cleanOriginal');
    print('[MemorizationService] Spoken: $spoken');
    print('[MemorizationService] Clean Spoken: $cleanSpoken');

    // Split into words
    final originalWords = cleanOriginal.split(' ').where((w) => w.isNotEmpty).toList();
    final spokenWords = cleanSpoken.split(' ').where((w) => w.isNotEmpty).toList();

    print('[MemorizationService] Original Words: $originalWords');
    print('[MemorizationService] Spoken Words: $spokenWords');

    if (originalWords.isEmpty) return 0.0;
    if (spokenWords.isEmpty) return 0.0;

    // Check for Quranic abbreviations first
    final abbreviationResult = _checkAbbreviationMatch(originalWords, spokenWords);
    if (abbreviationResult != null) return abbreviationResult;

    // Calculate word-by-word similarity with position awareness
    // This is more accurate than character-level matching
    double totalSimilarity = 0.0;
    int matchedWords = 0;

    for (int i = 0; i < originalWords.length; i++) {
      final originalWord = originalWords[i];

      // Try to find best match in spoken words
      double bestMatch = 0.0;
      int bestIndex = -1;

      for (int j = 0; j < spokenWords.length; j++) {
        final spokenWord = spokenWords[j];
        final similarity = _calculateWordSimilarity(originalWord, spokenWord);
        if (similarity > bestMatch) {
          bestMatch = similarity;
          bestIndex = j;
        }
      }

      // Weight matches by position proximity (closer = higher weight)
      if (bestIndex >= 0) {
        final positionBonus = _calculatePositionBonus(i, bestIndex, originalWords.length, spokenWords.length);
        final weightedSimilarity = bestMatch * positionBonus;
        totalSimilarity += weightedSimilarity;

        if (bestMatch >= 0.6) {
          matchedWords++;
        }
      }
    }

    // Calculate final similarity percentage
    final wordCountSimilarity = (matchedWords / originalWords.length) * 100;
    final charSimilarity = (totalSimilarity / originalWords.length) * 100;

    // Combine both metrics for better accuracy
    final finalSimilarity = (wordCountSimilarity * 0.6) + (charSimilarity * 0.4);

    print('[MemorizationService] Word count similarity: $wordCountSimilarity%');
    print('[MemorizationService] Char similarity: $charSimilarity%');
    print('[MemorizationService] Final similarity: $finalSimilarity%');

    return finalSimilarity.clamp(0.0, 100.0);
  }

  /// Check if spoken text matches Quranic abbreviations (letter names)
  static double? _checkAbbreviationMatch(List<String> originalWords, List<String> spokenWords) {
    for (final originalWord in originalWords) {
      if (_quranAbbreviations.containsKey(originalWord)) {
        // Check if spoken words match any of the abbreviation variations
        final variations = _quranAbbreviations[originalWord]!;
        for (final variation in variations) {
          final variationWords = variation.split(' ').where((w) => w.isNotEmpty).toList();
          if (_wordsMatch(spokenWords, variationWords)) {
            print('[MemorizationService] Abbreviation match: $originalWord -> $variation');
            return 100.0; // Perfect match for abbreviation
          }
        }
      }
    }
    return null;
  }

  /// Calculate position bonus for word matching
  /// Words in similar positions get higher scores
  static double _calculatePositionBonus(int originalIndex, int spokenIndex, int originalLength, int spokenLength) {
    if (originalLength <= 1 || spokenLength <= 1) return 1.0;

    // Normalize positions to 0-1 range
    final originalPos = originalIndex / (originalLength - 1);
    final spokenPos = spokenIndex / (spokenLength - 1);

    // Calculate distance between positions
    final positionDistance = (originalPos - spokenPos).abs();

    // Bonus decreases with distance: 1.0 for same position, 0.5 for max distance
    return 1.0 - (positionDistance * 0.5);
  }

  /// Check if two word lists match (fuzzy matching)
  static bool _wordsMatch(List<String> words1, List<String> words2) {
    if (words1.isEmpty || words2.isEmpty) return false;

    // Check if all words in words2 appear in words1 or match with high similarity
    int matches = 0;
    for (final word2 in words2) {
      bool found = false;
      for (final word1 in words1) {
        if (word1 == word2 || _calculateWordSimilarity(word1, word2) > 0.6) { // Lowered threshold
          found = true;
          matches++;
          break;
        }
      }
      if (!found) return false;
    }

    // Return true if at least 60% of words match (lowered from 70%)
    return (matches / words2.length) >= 0.6;
  }

  /// Calculate similarity between two words
  static double _calculateWordSimilarity(String word1, String word2) {
    if (word1 == word2) return 1.0;
    if (word1.isEmpty || word2.isEmpty) return 0.0;

    // Normalize for comparison (handle common speech recognition variations)
    final normalized1 = _normalizeForComparison(word1);
    final normalized2 = _normalizeForComparison(word2);

    if (normalized1 == normalized2) return 1.0;

    // Calculate Levenshtein distance (edit distance)
    final distance = _levenshteinDistance(normalized1, normalized2);
    final maxLength = normalized1.length > normalized2.length
        ? normalized1.length
        : normalized2.length;

    return 1.0 - (distance / maxLength);
  }

  /// Normalize word for comparison (handle phonetic variations)
  static String _normalizeForComparison(String word) {
    return word
        .replaceAll('ا', 'أ')  // Normalize alif variations
        .replaceAll('ى', 'ي')  // Alif maqsura to ya
        .replaceAll('ة', 'ه')  // Ta marbuta to ha
        .replaceAll('ؤ', 'و')  // Waw with hamza
        .replaceAll('ئ', 'ي'); // Ya with hamza
  }

  /// Calculate Levenshtein distance between two strings
  static int _levenshteinDistance(String s1, String s2) {
    final m = s1.length;
    final n = s2.length;

    if (m == 0) return n;
    if (n == 0) return m;

    final dp = List.generate(m + 1, (i) => List.filled(n + 1, 0));

    for (int i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (int j = 0; j <= n; j++) {
      dp[0][j] = j;
    }

    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        if (s1[i - 1] == s2[j - 1]) {
          dp[i][j] = dp[i - 1][j - 1];
        } else {
          dp[i][j] = 1 + _min(dp[i - 1][j], dp[i][j - 1], dp[i - 1][j - 1]);
        }
      }
    }

    return dp[m][n];
  }

  static int _min(int a, int b, int c) {
    final minAB = a < b ? a : b;
    return minAB < c ? minAB : c;
  }

  /// Normalize Arabic text (remove diacritics, spaces, etc.)
  static String _normalizeArabicText(String text) {
    // Remove ALL diacritics and Quranic-specific marks
    // This includes: Tashkeel, Hamza Wasla, Tatweel, and all Quranic symbols
    String normalized = text;

    // Remove specific problematic characters one by one for clarity
    // Hamza Wasla (ٱ)
    normalized = normalized.replaceAll('ٱ', 'ا');
    // Tatweel (ـ)
    normalized = normalized.replaceAll('ـ', '');

    // Remove all diacritics (Tashkeel) and Quranic annotation marks
    normalized = normalized.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '');

    // Remove Arabic punctuation
    normalized = normalized.replaceAll(RegExp(r'[،۔]'), '');

    // Remove special Quranic symbols
    normalized = normalized.replaceAll(RegExp(r'[ۚۖۗۘۙۚۛۜ۝۞ۣ۟۠ۡۢۤۥۦۧۨ۩۪ۭ۫۬ۮۯ۰۱۲۳۴۵۶۷۸۹ۺۻۼ۽۾ۿ]'), '');

    // Remove extra spaces
    normalized = normalized.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Remove any remaining Quranic-specific marks
    normalized = normalized.replaceAll(RegExp(r'[\u0671\u0640]'), ''); // Hamza Wasla and Tatweel

    // Normalize common Arabic letter variations for speech recognition
    normalized = normalized
        .replaceAll('أ', 'ا')  // Alif with hamza above
        .replaceAll('إ', 'ا')  // Alif with hamza below
        .replaceAll('آ', 'ا')  // Alif with madda
        .replaceAll('ى', 'ي')  // Alif maqsura to ya
        .replaceAll('ة', 'ه')  // Ta marbuta to ha (common in speech)
        .replaceAll('ؤ', 'و')  // Waw with hamza
        .replaceAll('ئ', 'ي'); // Ya with hamza

    return normalized.trim();
  }

  /// Save memorization progress
  static Future<void> saveMemorizationProgress({
    required String surahId,
    required int verseNumber,
    required double similarity,
    required String recognizedText,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'memorization_${surahId}_$verseNumber';

      final data = {
        'similarity': similarity,
        'recognizedText': recognizedText,
        'timestamp': DateTime.now().toIso8601String(),
        'attempts': await _getAttemptCount(surahId, verseNumber) + 1,
      };

      await prefs.setString(key, jsonEncode(data));
      print('[MemorizationService] Saved progress for $surahId:$verseNumber');
    } catch (e) {
      print('[MemorizationService] Error saving progress: $e');
    }
  }

  /// Get memorization progress
  static Future<Map<String, dynamic>?> getMemorizationProgress(
    String surahId,
    int verseNumber,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'memorization_${surahId}_$verseNumber';
      final data = prefs.getString(key);

      if (data != null) {
        return jsonDecode(data);
      }
      return null;
    } catch (e) {
      print('[MemorizationService] Error getting progress: $e');
      return null;
    }
  }

  /// Get attempt count
  static Future<int> _getAttemptCount(String surahId, int verseNumber) async {
    final progress = await getMemorizationProgress(surahId, verseNumber);
    return progress?['attempts'] ?? 0;
  }

  /// Check if verse is memorized (similarity >= 65%)
  static Future<bool> isVerseMemorized(String surahId, int verseNumber) async {
    final progress = await getMemorizationProgress(surahId, verseNumber);
    if (progress == null) return false;
    return (progress['similarity'] as num) >= 65.0;
  }

  /// Get overall memorization progress for a surah
  static Future<Map<String, dynamic>> getSurahProgress(String surahId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      final surahKeys = keys.where((k) => k.startsWith('memorization_$surahId'));

      int totalAttempts = 0;
      int memorizedCount = 0;
      int totalVerses = surahKeys.length;

      for (final key in surahKeys) {
        final data = prefs.getString(key);
        if (data != null) {
          final decoded = jsonDecode(data);
          totalAttempts += int.tryParse(decoded['attempts']) ?? 0;
          if ((decoded['similarity'] as num) >= 65.0) {
            memorizedCount++;
          }
        }
      }

      return {
        'totalVerses': totalVerses,
        'memorizedCount': memorizedCount,
        'totalAttempts': totalAttempts,
        'progressPercentage': totalVerses > 0
            ? (memorizedCount / totalVerses) * 100
            : 0.0,
      };
    } catch (e) {
      print('[MemorizationService] Error getting surah progress: $e');
      return {
        'totalVerses': 0,
        'memorizedCount': 0,
        'totalAttempts': 0,
        'progressPercentage': 0.0,
      };
    }
  }

  /// Reset memorization progress for a verse
  static Future<void> resetVerseProgress(String surahId, int verseNumber) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'memorization_${surahId}_$verseNumber';
      await prefs.remove(key);
      print('[MemorizationService] Reset progress for $surahId:$verseNumber');
    } catch (e) {
      print('[MemorizationService] Error resetting progress: $e');
    }
  }

  /// Reset all memorization progress
  static Future<void> resetAllProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      for (final key in keys) {
        if (key.startsWith('memorization_')) {
          await prefs.remove(key);
        }
      }
      print('[MemorizationService] Reset all progress');
    } catch (e) {
      print('[MemorizationService] Error resetting all progress: $e');
    }
  }

  /// Cleanup
  static void dispose() {
    _speechToText = null;
    _isInitialized = false;
    _isListening = false;
    print('[MemorizationService] Disposed');
  }
}
