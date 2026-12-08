// ignore_for_file: avoid_print

import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:islamic_app/models/surah.dart';

class SurahsListServices {
  static QuranChapters? _cachedChapters;

  /// Load Quran chapters from local JSON asset
  static Future<QuranChapters> loadLocalChapters() async {
    try {
      if (_cachedChapters != null) {
        return _cachedChapters!;
      }
      final String jsonString =
          await rootBundle.loadString('assets/data/Quran.JSON');
      final Map<String, dynamic> jsonMap = json.decode(jsonString);
      _cachedChapters = QuranChapters.fromJson(jsonMap);
      return _cachedChapters!;
    } catch (e, stackTrace) {
      print("❌ Error loading Quran chapters: $e");
      print("📍 StackTrace: $stackTrace");
      throw const QuranDataException(
          "Failed to load Quran chapters from assets.");
    }
  }
}

/// Custom exception for Quran data loading issues
class QuranDataException implements Exception {
  final String message;
  const QuranDataException(this.message);

  @override
  String toString() => "QuranDataException: $message";
}
