import 'package:flutter_tts/flutter_tts.dart';
import 'notification_constants.dart';
import 'app_logger.dart';
import '../globals.dart';

/// Text-to-Speech service for Arabic prayer announcements
class TTSService {
  static FlutterTts? _flutterTts;
  static bool _isInitialized = false;


  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      _flutterTts = FlutterTts();
      await _flutterTts!.setLanguage('ar');
      await _flutterTts!.setVoice({
        'name': 'ar-xa-x-are-local',
        'locale': 'ar',
      });
      await _flutterTts!.setSpeechRate(0.6);
      await _flutterTts!.setVolume(1.0);
      await _flutterTts!.setPitch(1.0);
      await _flutterTts!.setSharedInstance(true);

      _isInitialized = true;

      AppLogger.log('[TTSService] Initialized successfully');
    } catch (e) {
      AppLogger.log('[TTSService] Initialization error: $e');
    }
  }


  static Future<void> testArabicVoice(String voiceName) async {
    if (_flutterTts == null) return;

    try {
      await _flutterTts!.stop();

      await _flutterTts!.setVoice({
        'name': voiceName,
        'locale': 'ar',
      });

      AppLogger.log('[TTSService] Testing voice: $voiceName');

      await _flutterTts!.speak(
        'السلام عليكم ورحمة الله وبركاته، '
            'حان الآن وقت الصلاة',
      );
    } catch (e) {
      AppLogger.log('[TTSService] Voice test error: $e');
    }
  }



  /// Speak prayer reminder announcement
  static Future<void> speakPrayerReminder(String prayerName) async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_flutterTts == null) {
      AppLogger.log('[TTSService] TTS not available');
      return;
    }

    try {
      final isEnglish = Globals.languageState ?? true;
      String announcement;

      if (isEnglish) {
        announcement = '$prayerName prayer is approaching';
      } else {
        // Arabic announcement with prayer name
        final arabicPrayerName = _getArabicPrayerName(prayerName);
        announcement = 'اقتربت صلاة $arabicPrayerName';
      }

      AppLogger.log('[TTSService] Speaking: $announcement');

      // Stop any current speech
      await _flutterTts!.stop();

      // Speak the announcement
      await _flutterTts!.speak(announcement);

      AppLogger.log('[TTSService] Speech started successfully');
    } catch (e) {
      AppLogger.log('[TTSService] Error speaking: $e');
    }
  }

  /// Speak prayer time announcement
  static Future<void> speakPrayerTime(String prayerName) async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_flutterTts == null) {
      AppLogger.log('[TTSService] TTS not available');
      return;
    }

    try {
      final isEnglish = Globals.languageState ?? true;
      String announcement;

      if (isEnglish) {
        announcement = 'It is time for $prayerName prayer';
      } else {
        // Arabic announcement with prayer name
        final arabicPrayerName = _getArabicPrayerName(prayerName);
        announcement = 'حان الآن وقت صلاة $arabicPrayerName';
      }

      AppLogger.log('[TTSService] Speaking: $announcement');

      // Stop any current speech
      await _flutterTts!.stop();

      // Speak the announcement
      await _flutterTts!.speak(announcement);

      AppLogger.log('[TTSService] Speech started successfully');
    } catch (e) {
      AppLogger.log('[TTSService] Error speaking: $e');
    }
  }

  /// Speak test reminder announcement
  static Future<void> speakTestReminder() async {
    if (!_isInitialized) {
      await initialize();
    }

    if (_flutterTts == null) {
      AppLogger.log('[TTSService] TTS not available');
      return;
    }

    try {
      final isEnglish = Globals.languageState ?? true;
      String announcement;

      if (isEnglish) {
        announcement = 'This is a test prayer reminder';
      } else {
        announcement = 'اختبار تذكير الصلاة';
      }

      AppLogger.log('[TTSService] Speaking test reminder: $announcement');

      // Stop any current speech
      await _flutterTts!.stop();

      // Speak the announcement
      await _flutterTts!.speak(announcement);

      AppLogger.log('[TTSService] Test reminder speech started successfully');
    } catch (e) {
      AppLogger.log('[TTSService] Error speaking test reminder: $e');
    }
  }

  /// Stop current speech
  static Future<void> stop() async {
    if (_flutterTts == null) return;

    try {
      await _flutterTts!.stop();
      AppLogger.log('[TTSService] Speech stopped');
    } catch (e) {
      AppLogger.log('[TTSService] Error stopping speech: $e');
    }
  }

  /// Get Arabic prayer name
  static String _getArabicPrayerName(String prayerName) {
    return NotificationConstants.prayerNamesArabic[prayerName] ?? prayerName;
  }

  /// Cleanup
  static void dispose() {
    _flutterTts = null;
    _isInitialized = false;
    AppLogger.log('[TTSService] Disposed');
  }
}
