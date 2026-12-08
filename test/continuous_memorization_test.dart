import 'package:flutter_test/flutter_test.dart';
import 'package:islamic_app/services/memorization_service.dart';

void main() {
  final fatihahVerses = [
    'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
    'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ',
    'ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
    'مَـٰلِكِ يَوْمِ ٱلدِّينِ',
  ].map(MemorizationService.normalizeAndSplitWords).toList();

  test('verifies multiple consecutive verses in one continuous speech', () {
    final spoken = MemorizationService.normalizeAndSplitWords(
      'بسم الله الرحمن الرحيم الحمد لله رب العالمين الرحمن الرحيم مالك يوم الدين',
    );

    final result = MemorizationService.evaluateContinuousRecitation(
      verseWordsList: fatihahVerses,
      startIndex: 0,
      allSpokenWords: spoken,
      processedWordCount: 0,
      flushCurrent: false,
      allowSkipLeadingIntro: true,
      surahId: 1,
    );

    expect(result.verifiedVerses.length, 4);
    expect(result.verifiedVerses.every((v) => v.isCorrect), isTrue);
    expect(result.nextVerseIndex, 4);
    expect(result.consumedWords, spoken.length);
  });

  test('marks wrong verse incorrect and immediately verifies subsequent verses', () {
    final spoken = MemorizationService.normalizeAndSplitWords(
      'بسم الله الرحمن الرحيم كلام خاطئ تماما مالك يوم الدين',
    );
    // Note: verse 0 matches, verse 1 ("الحمد لله رب العالمين") is wrong/skipped,
    // verse 2 ("الرحمن الرحيم") is skipped, verse 3 ("مالك يوم الدين") matches.
    final result = MemorizationService.evaluateContinuousRecitation(
      verseWordsList: fatihahVerses,
      startIndex: 0,
      allSpokenWords: spoken,
      processedWordCount: 0,
      flushCurrent: false,
      allowSkipLeadingIntro: true,
      surahId: 1,
    );

    expect(result.verifiedVerses.length, 4);
    expect(result.verifiedVerses[0].verseIndex, 0);
    expect(result.verifiedVerses[0].isCorrect, isTrue);
    expect(result.verifiedVerses[1].verseIndex, 1);
    expect(result.verifiedVerses[1].isCorrect, isFalse);
    expect(result.verifiedVerses[2].verseIndex, 2);
    expect(result.verifiedVerses[2].isCorrect, isFalse);
    expect(result.verifiedVerses[3].verseIndex, 3);
    expect(result.verifiedVerses[3].isCorrect, isTrue);
    expect(result.nextVerseIndex, 4);
  });

  test('handles leading isti-adha and basmala for non-Fatihah surah', () {
    final baqarahStart = [
      ' الٓمٓ',
      'ذَٰلِكَ ٱلْكِتَـٰبُ لَا رَيْبَ ۛ فِيهِ ۛ هُدًى لِّلْمُتَّقِينَ',
    ].map(MemorizationService.normalizeAndSplitWords).toList();

    final spoken = MemorizationService.normalizeAndSplitWords(
      'أعوذ بالله من الشيطان الرجيم بسم الله الرحمن الرحيم الف لام ميم ذلك الكتاب لا ريب فيه هدى للمتقين',
    );

    final result = MemorizationService.evaluateContinuousRecitation(
      verseWordsList: baqarahStart,
      startIndex: 0,
      allSpokenWords: spoken,
      processedWordCount: 0,
      flushCurrent: false,
      allowSkipLeadingIntro: true,
      surahId: 2,
    );

    expect(result.verifiedVerses.length, 2);
    expect(result.verifiedVerses[0].isCorrect, isTrue);
    expect(result.verifiedVerses[1].isCorrect, isTrue);
    expect(result.nextVerseIndex, 2);
  });

  test('does not prematurely mark partial mid-verse speech as incorrect', () {
    final spoken = MemorizationService.normalizeAndSplitWords('الحمد لله');

    final result = MemorizationService.evaluateContinuousRecitation(
      verseWordsList: fatihahVerses,
      startIndex: 1,
      allSpokenWords: spoken,
      processedWordCount: 0,
      flushCurrent: false,
      allowSkipLeadingIntro: false,
      surahId: 1,
    );

    expect(result.verifiedVerses, isEmpty);
    expect(result.nextVerseIndex, 1);
    expect(result.consumedWords, 0);
  });

  test('flushes wrong final verse safely without RangeError on last verse', () {
    final spoken = MemorizationService.normalizeAndSplitWords('كلام مختلف تماما');

    final result = MemorizationService.evaluateContinuousRecitation(
      verseWordsList: fatihahVerses,
      startIndex: 3,
      allSpokenWords: spoken,
      processedWordCount: 0,
      flushCurrent: true,
      allowSkipLeadingIntro: false,
      surahId: 1,
    );

    expect(result.verifiedVerses.length, 1);
    expect(result.verifiedVerses[0].verseIndex, 3);
    expect(result.verifiedVerses[0].isCorrect, isFalse);
    expect(result.nextVerseIndex, 4);
  });
}
