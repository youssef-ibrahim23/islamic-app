/// Centralized notification constants and utilities
class NotificationConstants {
  // Channel IDs
  static const String prayerChannel = 'prayer_channel';
  static const String prayerScheduleChannel = 'prayer_schedule_channel';
  static const String azkarReminderChannel = 'azkar_reminder_channel';
  static const String prayerReminderChannel = 'prayer_reminder_channel';
  // Test channel removed for production

  // Channel Names
  static const String prayerChannelName = 'Prayer Notifications';
  static const String prayerScheduleChannelName = 'Prayer Time Scheduler';
  static const String azkarReminderChannelName = 'Azkar Reminders';
  static const String prayerReminderChannelName = 'Prayer Reminders';
  // Test channel name removed for production

  // Channel Descriptions
  static const String prayerChannelDescription =
      'Channel for prayer time alerts';
  static const String prayerScheduleChannelDescription =
      'Channel for prayer scheduling notifications';
  static const String azkarReminderChannelDescription =
      'Channel for Azkar and Quran reminders';
  static const String prayerReminderChannelDescription =
      'Channel for prayer time reminders (10 minutes before)';
  // Test channel description removed for production

  // Notification IDs
  static const int nextPrayerNotificationId = 1001;
  // Test notification IDs removed for production
  static const int morningAzkarId = 999997;
  static const int eveningAzkarId = 999996;
  static const int sleepingAzkarId = 999995;
  static const int quranReminderId = 999998;
  static const int surahKahfId = 999994;
  static const int fridaySalawatId = 999929;
  static const int thursdaySalawatBaseId = 999930;
  static const int thursdaySalawatScheduleCount = 26;

  // Prayer reminder notification IDs (10 minutes before prayer)
  static const int fajrReminderId = 2001;
  static const int dhuhrReminderId = 2002;
  static const int asrReminderId = 2003;
  static const int maghribReminderId = 2004;
  static const int ishaReminderId = 2005;

  // Prayer name mappings
  static const Map<String, String> prayerNamesEnglish = {
    'Fajr': 'Fajr',
    'Dhuhr': 'Dhuhr',
    'Asr': 'Asr',
    'Maghrib': 'Maghrib',
    'Isha': 'Isha',
  };

  static const Map<String, String> prayerNamesArabic = {
    'Fajr': 'الفجر',
    'Dhuhr': 'الظهر',
    'Asr': 'العصر',
    'Maghrib': 'المغرب',
    'Isha': 'العشاء',
  };

  // Prayer order for scheduling
  static const List<String> orderedPrayers = [
    'Fajr',
    'Dhuhr',
    'Asr',
    'Maghrib',
    'Isha',
  ];

  // Generate prayer notification ID
  static int generatePrayerNotificationId(String prayerName) {
    switch (prayerName) {
      case 'Fajr':
        return 1001;
      case 'Dhuhr':
        return 1002;
      case 'Asr':
        return 1003;
      case 'Maghrib':
        return 1004;
      case 'Isha':
        return 1005;
      default:
        return 1000;
    }
  }

  // Generate prayer reminder notification ID (10 minutes before)
  static int generatePrayerReminderId(String prayerName) {
    switch (prayerName) {
      case 'Fajr':
        return fajrReminderId;
      case 'Dhuhr':
        return dhuhrReminderId;
      case 'Asr':
        return asrReminderId;
      case 'Maghrib':
        return maghribReminderId;
      case 'Isha':
        return ishaReminderId;
      default:
        return 2000;
    }
  }

  // Get prayer display name based on language
  static String getPrayerDisplayName(String prayerName, bool isEnglish) {
    if (isEnglish) {
      return prayerNamesEnglish[prayerName] ?? prayerName;
    } else {
      return prayerNamesArabic[prayerName] ?? prayerName;
    }
  }

  // Get next prayer name based on current time
  static String getNextPrayerByHour() {
    final hour = DateTime.now().hour;
    if (hour >= 19 || hour < 5) return 'Fajr';
    if (hour < 12) return 'Dhuhr';
    if (hour < 16) return 'Asr';
    if (hour < 19) return 'Maghrib';
    return 'Isha';
  }
}
