import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:islamic_app/models/verse.dart';

class VerseSearchMatch {
  final int surahId;
  final int verseNumber;
  final Verse verse;

  const VerseSearchMatch({
    required this.surahId,
    required this.verseNumber,
    required this.verse,
  });
}

class VerseSearchResult {
  final List<VerseSearchMatch> matches;
  final int totalCount;

  const VerseSearchResult({
    required this.matches,
    required this.totalCount,
  });
}

class _IndexedVerse {
  final int surahId;
  final int verseNumber;
  final Verse verse;
  final String normalizedPlain;
  final String normalizedExpanded;
  final List<String> plainWords;
  final List<String> expandedWords;

  const _IndexedVerse({
    required this.surahId,
    required this.verseNumber,
    required this.verse,
    required this.normalizedPlain,
    required this.normalizedExpanded,
    required this.plainWords,
    required this.expandedWords,
  });
}

class QuranServices {
  static Map<int, List<Verse>>? _cachedVersesBySurah;
  static List<_IndexedVerse>? _cachedSearchIndex;
  static Future<void>? _loadingFuture;

  static final RegExp _diacriticsRegex =
      RegExp(r'[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED]');
  static final RegExp _daggerAlifRegex = RegExp(r'\u0670');
  static final RegExp _alifVariationsRegex = RegExp(r'[إأٱآ]');
  static final RegExp _punctuationRegex = RegExp(r'[،؛؟ـ۔\u06DD\u06DE]');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');

  static bool get isSearchIndexReady => _cachedSearchIndex != null;

  /// Normalizes Arabic text for search by removing diacritics/punctuation and
  /// unifying common letter variants. When [expandDaggerAlif] is true,
  /// Uthmani superscript alef (`\u0670`) is converted to `ا` so standard
  /// Imla'ei spellings like `الكتاب` or `الصراط` match Uthmani text.
  static String normalizeArabicForSearch(
    String input, {
    bool expandDaggerAlif = false,
  }) {
    String normalized = input
        .replaceAll(_alifVariationsRegex, 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll('ة', 'ه');

    normalized = normalized.replaceAll(_diacriticsRegex, '');
    normalized = normalized.replaceAll(
      _daggerAlifRegex,
      expandDaggerAlif ? 'ا' : '',
    );
    normalized = normalized.replaceAll(_punctuationRegex, '');
    if (expandDaggerAlif) {
      normalized = normalized.replaceAll('ءا', 'ا');
    }

    return normalized.replaceAll(_whitespaceRegex, ' ').trim();
  }

  /// Converts Arabic-Indic digits (`٠-٩`) to ASCII digits (`0-9`).
  static String toLatinDigits(String input) {
    const map = {
      '٠': '0',
      '١': '1',
      '٢': '2',
      '٣': '3',
      '٤': '4',
      '٥': '5',
      '٦': '6',
      '٧': '7',
      '٨': '8',
      '٩': '9',
    };
    return input.split('').map((c) => map[c] ?? c).join();
  }

  /// Loads and caches all Quran verses grouped by surah and indexed for search.
  static Future<void> ensureVersesLoaded() async {
    if (_cachedVersesBySurah != null && _cachedSearchIndex != null) {
      return;
    }
    if (_loadingFuture != null) {
      return _loadingFuture;
    }

    _loadingFuture = _loadAndIndexVerses();
    try {
      await _loadingFuture;
    } finally {
      _loadingFuture = null;
    }
  }

  static Future<void> _loadAndIndexVerses() async {
    final String jsonString =
        await rootBundle.loadString('assets/data/Surah.JSON');
    final Map<String, dynamic> jsonMap = json.decode(jsonString);

    final List<dynamic> rawVerses = jsonMap['verses'];
    final Map<int, List<Verse>> grouped = {};
    final List<_IndexedVerse> index = [];

    for (final verseJson in rawVerses) {
      final verse = Verse.fromJson(verseJson);
      final parts = verse.verseKey.split(':');
      if (parts.length != 2) continue;
      final int? verseSurahId = int.tryParse(parts[0]);
      final int? verseNumber = int.tryParse(parts[1]);
      if (verseSurahId == null || verseNumber == null) continue;

      final rawTokens = verse.textUthmani.split(_whitespaceRegex);
      final plainWords = <String>[];
      final expandedWords = <String>[];
      for (final token in rawTokens) {
        final plain = normalizeArabicForSearch(token);
        final expanded = normalizeArabicForSearch(token, expandDaggerAlif: true);
        if (plain.isEmpty && expanded.isEmpty) continue;
        plainWords.add(plain);
        expandedWords.add(expanded);
      }

      grouped.putIfAbsent(verseSurahId, () => <Verse>[]).add(verse);
      index.add(
        _IndexedVerse(
          surahId: verseSurahId,
          verseNumber: verseNumber,
          verse: verse,
          normalizedPlain: plainWords.join(' '),
          normalizedExpanded: expandedWords.join(' '),
          plainWords: plainWords,
          expandedWords: expandedWords,
        ),
      );
    }

    _cachedVersesBySurah = grouped;
    _cachedSearchIndex = index;
  }

  /// Searches cached verses synchronously. Returns empty if not loaded yet.
  static VerseSearchResult searchVersesSync(
    String rawQuery, {
    int limit = 100,
  }) {
    final index = _cachedSearchIndex;
    if (index == null) {
      return const VerseSearchResult(matches: [], totalCount: 0);
    }

    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) {
      return const VerseSearchResult(matches: [], totalCount: 0);
    }

    final normalizedQuery = normalizeArabicForSearch(trimmed);
    final queryWords = normalizedQuery.isEmpty
        ? const <String>[]
        : normalizedQuery.split(' ');
    final keyQuery = toLatinDigits(trimmed).replaceAll(' ', '');
    final hasKeyColon = keyQuery.contains(':');

    if (normalizedQuery.length < 2 && !hasKeyColon) {
      return const VerseSearchResult(matches: [], totalCount: 0);
    }

    final matches = <VerseSearchMatch>[];
    int totalCount = 0;

    for (final entry in index) {
      final keyMatched =
          hasKeyColon && entry.verse.verseKey.contains(keyQuery);
      final textMatched = normalizedQuery.length >= 2 &&
          (entry.normalizedPlain.contains(normalizedQuery) ||
              entry.normalizedExpanded.contains(normalizedQuery) ||
              (queryWords.length >= 2 &&
                  _matchesMultiWord(entry, queryWords)));

      if (keyMatched || textMatched) {
        totalCount++;
        if (matches.length < limit) {
          matches.add(
            VerseSearchMatch(
              surahId: entry.surahId,
              verseNumber: entry.verseNumber,
              verse: entry.verse,
            ),
          );
        }
      }
    }

    return VerseSearchResult(matches: matches, totalCount: totalCount);
  }

  static bool _matchesMultiWord(_IndexedVerse entry, List<String> qWords) {
    final n = qWords.length;
    final plainWords = entry.plainWords;
    final expandedWords = entry.expandedWords;
    if (plainWords.length < n) return false;

    final first = qWords[0];
    if (!entry.normalizedPlain.contains(first) &&
        !entry.normalizedExpanded.contains(first)) {
      return false;
    }

    for (int start = 0; start <= plainWords.length - n; start++) {
      if (!plainWords[start].endsWith(first) &&
          !expandedWords[start].endsWith(first)) {
        continue;
      }

      bool allMatched = true;
      for (int offset = 1; offset < n - 1; offset++) {
        final q = qWords[offset];
        if (plainWords[start + offset] != q &&
            expandedWords[start + offset] != q) {
          allMatched = false;
          break;
        }
      }
      if (!allMatched) continue;

      final last = qWords[n - 1];
      final pLast = plainWords[start + n - 1];
      final eLast = expandedWords[start + n - 1];
      if (pLast.startsWith(last) || eLast.startsWith(last)) {
        return true;
      }
    }

    return false;
  }

  /// Loads verses if needed and searches across all Quran verses.
  static Future<VerseSearchResult> searchVerses(
    String rawQuery, {
    int limit = 100,
  }) async {
    await ensureVersesLoaded();
    return searchVersesSync(rawQuery, limit: limit);
  }

  /// Loads verses from local JSON and filters them by the given surahId
  static Future<QuranVerses> loadLocalVerses(int surahId) async {
    try {
      await ensureVersesLoaded();

      final filteredVerses = List<Verse>.from(
        _cachedVersesBySurah![surahId] ?? const <Verse>[],
      );
      return QuranVerses(verses: filteredVerses);
    } catch (e, stackTrace) {
      print("❌ Error loading Quran verses for surah ID $surahId: $e");
      print("📍 StackTrace: $stackTrace");
      throw QuranVerseLoadException(
          "Failed to load verses for Surah $surahId.");
    }
  }
}

/// Custom exception for Quran verse loading issues
class QuranVerseLoadException implements Exception {
  final String message;
  const QuranVerseLoadException(this.message);

  @override
  String toString() => "QuranVerseLoadException: $message";
}
