package com.youssef.islamic_app

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.os.Build
import android.os.PowerManager
import android.speech.tts.TextToSpeech
import android.util.Log
import java.util.Locale

class PrayerReminderReceiver : BroadcastReceiver() {

    companion object {
        private const val TAG = "IslamicApp-PrayerReminder"
        private const val CHANNEL_ID = "prayer_reminder_channel_native"
        private const val CHANNEL_NAME = "Prayer Reminders"
        private const val ACTION_PRAYER_REMINDER = "com.youssef.islamic_app.PRAYER_REMINDER"
        private const val REQUEST_CODE_BASE = 3000

        private var textToSpeech: TextToSpeech? = null
        private var isTtsReady = false
        private var pendingSpeechText: String? = null
        private var pendingSpeechIsEnglish = true
        private var selectedVoice: android.speech.tts.Voice? = null
        private var wakeLock: PowerManager.WakeLock? = null

        fun schedulePrayerReminder(
            context: Context,
            triggerTime: Long,
            prayerName: String,
            prayerNameArabic: String,
            isEnglish: Boolean
        ) {
            try {
                val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val intent = Intent(context, PrayerReminderReceiver::class.java).apply {
                    action = ACTION_PRAYER_REMINDER
                    putExtra("prayer_name", prayerName)
                    putExtra("prayer_name_arabic", prayerNameArabic)
                    putExtra("is_english", isEnglish)
                }

                val requestCode = REQUEST_CODE_BASE + prayerName.hashCode() % 1000
                val pendingIntent = PendingIntent.getBroadcast(
                    context,
                    requestCode,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                Log.d(TAG, "⏰ Scheduling prayer reminder for $prayerName at ${java.util.Date(triggerTime)}")

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerTime,
                        pendingIntent
                    )
                } else {
                    alarmManager.setExact(
                        AlarmManager.RTC_WAKEUP,
                        triggerTime,
                        pendingIntent
                    )
                }

                Log.i(TAG, "✅ Prayer reminder scheduled for: $prayerName")
            } catch (e: Exception) {
                Log.e(TAG, "💥 Failed to schedule prayer reminder: ${e.message}")
            }
        }

        fun cancelPrayerReminder(context: Context, prayerName: String) {
            try {
                val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                val intent = Intent(context, PrayerReminderReceiver::class.java).apply {
                    action = ACTION_PRAYER_REMINDER
                    putExtra("prayer_name", prayerName)
                }

                val requestCode = REQUEST_CODE_BASE + prayerName.hashCode() % 1000
                val pendingIntent = PendingIntent.getBroadcast(
                    context,
                    requestCode,
                    intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )

                alarmManager.cancel(pendingIntent)
                Log.i(TAG, "✅ Prayer reminder cancelled for: $prayerName")
            } catch (e: Exception) {
                Log.e(TAG, "💥 Failed to cancel prayer reminder: ${e.message}")
            }
        }

        fun cancelAllPrayerReminders(context: Context) {
            try {
                val prayers = listOf("Fajr", "Dhuhr", "Asr", "Maghrib", "Isha")
                prayers.forEach { prayer ->
                    cancelPrayerReminder(context, prayer)
                }
                Log.i(TAG, "✅ All prayer reminders cancelled")
            } catch (e: Exception) {
                Log.e(TAG, "💥 Failed to cancel all prayer reminders: ${e.message}")
            }
        }


        private fun initializeTts(context: Context) {
            if (textToSpeech == null) {
                textToSpeech = TextToSpeech(
                    context.applicationContext
                ) { status ->

                    if (status == TextToSpeech.SUCCESS) {
                        val tts = textToSpeech ?: return@TextToSpeech

                        // Match Flutter TTS configuration exactly
                        // Flutter: setLanguage('ar')
                        val langResult = tts.setLanguage(Locale("ar"))

                        if (
                            langResult == TextToSpeech.LANG_MISSING_DATA ||
                            langResult == TextToSpeech.LANG_NOT_SUPPORTED
                        ) {
                            tts.setLanguage(Locale("ar", "SA"))
                        }

                        // Flutter: setSpeechRate(1.5)
                        tts.setSpeechRate(0.6f)

                        // Flutter: setPitch(1.0)
                        tts.setPitch(1.0f)

                        // Flutter: setVolume(1.0) - handled in performSpeak
                        // Flutter: setSharedInstance(true) - not applicable to native

                        isTtsReady = true

                        // Match Flutter voice: 'ar-xa-x-are-local'
                        selectArabicVoice(tts)

                        Log.i(TAG, "TTS initialized successfully with Flutter-matching config")

                        // Speak any utterance that was queued while TTS was initializing
                        pendingSpeechText?.let { pendingText ->
                            pendingSpeechText = null
                            val pendingEnglish = pendingSpeechIsEnglish
                            performSpeak(pendingText, pendingEnglish, context)
                        }
                    } else {
                        isTtsReady = false
                        Log.e(TAG, "TTS initialization failed")
                        // Allow retry on next reminder
                        textToSpeech?.shutdown()
                        textToSpeech = null
                    }
                }
            }
        }


        private fun speakText(
            context: Context,
            text: String,
            isEnglish: Boolean
        ) {
            val tts = textToSpeech
            if (tts != null && isTtsReady) {
                performSpeak(text, isEnglish, context)
                return
            }

            // TTS is initializing asynchronously — queue the utterance
            pendingSpeechText = text
            pendingSpeechIsEnglish = isEnglish
            initializeTts(context)
        }

        // Pick the same Arabic voice used by Flutter TTS (ar-xa-x-are-local),
        // falling back to any installed Arabic voice
        private fun selectArabicVoice(tts: TextToSpeech) {
            val voices = tts.voices ?: return
            val arabicVoices = voices.filter {
                it.locale?.language == "ar" &&
                    it.features?.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) != true
            }
            if (arabicVoices.isEmpty()) {
                Log.w(TAG, "No installed Arabic TTS voice found")
                return
            }

            // Try to find exact Flutter voice: 'ar-xa-x-are-local'
            var preferred = arabicVoices.firstOrNull {
                it.name == "ar-xa-x-are-local" ||
                it.name?.contains("ar-xa-x-are", ignoreCase = true) == true
            }

            // Fallback to male voice if exact match not found
            if (preferred == null) {
                preferred = arabicVoices.firstOrNull {
                    it.name?.contains("male", ignoreCase = true) == true
                }
            }

            // Final fallback to first available Arabic voice
            if (preferred == null) {
                preferred = arabicVoices.first()
            }

            selectedVoice = preferred
            tts.voice = preferred
            Log.i(TAG, "TTS voice selected: ${preferred.name} (${preferred.locale})")
        }


        private fun performSpeak(text: String, isEnglish: Boolean, context: Context? = null) {
            val tts = textToSpeech ?: return
            if (isEnglish) {
                tts.setLanguage(Locale.ENGLISH)
            } else {
                // Match Flutter: setLanguage('ar')
                tts.setLanguage(Locale("ar"))
                // setLanguage can reset the voice — re-apply the selected Arabic voice
                selectedVoice?.let { tts.voice = it }
            }

            // Match Flutter: setSpeechRate(0.6)
            tts.setSpeechRate(0.6f)

            // Match Flutter: setPitch(1.0)
            tts.setPitch(1.0f)

            // Match Flutter: setVolume(1.0)
            val params = android.os.Bundle().apply {
                putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, 1.0f)
                // Also set stream type for proper audio routing
                putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, android.media.AudioManager.STREAM_MUSIC)
            }

            // Force maximum system volume for TTS stream
            try {
                // Get AudioManager from context if available
                val appContext = context ?: android.app.Application()
                val audioManager = appContext.getSystemService(Context.AUDIO_SERVICE) as android.media.AudioManager
                val maxVolume = audioManager.getStreamMaxVolume(android.media.AudioManager.STREAM_MUSIC)
                audioManager.setStreamVolume(android.media.AudioManager.STREAM_MUSIC, maxVolume, 0)
                Log.i(TAG, "🔊 Set TTS volume to max: $maxVolume")
            } catch (e: Exception) {
                Log.e(TAG, "⚠️ Could not set system volume: ${e.message}")
            }

            tts.speak(
                text,
                TextToSpeech.QUEUE_FLUSH,
                params,
                "prayer_reminder"
            )

            Log.i(TAG, "Speaking: $text")
        }


        private fun createNotificationChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Channel for prayer time reminders (10 minutes before)"
                    enableVibration(true)
                    enableLights(true)
                    setShowBadge(true)
                    // Set sound attributes for proper audio focus
                    val audioAttributes = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                    setSound(null, audioAttributes) // No sound, TTS will handle audio
                }
                val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                notificationManager.createNotificationChannel(channel)
            }
        }

        private fun showNotification(context: Context, prayerName: String, prayerNameArabic: String, isEnglish: Boolean) {
            val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            createNotificationChannel(context)

            val title = if (isEnglish) "Prayer Reminder ⏰" else "تذكير بالصلاة ⏰"
            val body = if (isEnglish) {
                "$prayerName prayer is approaching"
            } else {
                "اقتربت صلاة $prayerNameArabic"
            }

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                android.app.Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                android.app.Notification.Builder(context)
            }

            builder
                .setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(android.app.Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setPriority(android.app.Notification.PRIORITY_HIGH)

            // Create intent to open app when notification is tapped
            val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.setContentIntent(pendingIntent)

            val notificationId = 2000 + prayerName.hashCode() % 1000
            notificationManager.notify(notificationId, builder.build())
            Log.i(TAG, "✅ Notification shown for: $prayerName")
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_PRAYER_REMINDER) {
            Log.i(TAG, "🔔 Prayer reminder triggered!")

            // Use goAsync() to keep receiver alive for background TTS
            val pendingResult = goAsync()

            try {
                // Acquire wake lock to keep CPU alive during TTS
                val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = powerManager.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "IslamicApp:PrayerReminderWakeLock"
                ).apply {
                    acquire(15000) // 15 seconds timeout
                }
                Log.i(TAG, "🔋 WakeLock acquired")

                val prayerName = intent.getStringExtra("prayer_name") ?: "Unknown"
                val prayerNameArabic = intent.getStringExtra("prayer_name_arabic") ?: prayerName
                val isEnglish = intent.getBooleanExtra("is_english", true)

                Log.i(TAG, "🕌 Prayer: $prayerName ($prayerNameArabic), English: $isEnglish")

                // Always speak in Arabic regardless of app language
                val speechText = "اقتربت صلاة $prayerNameArabic"
                speakText(context, speechText, false)

                // Show notification
                showNotification(context, prayerName, prayerNameArabic, isEnglish)

                // Clean up TTS after a delay and finish pending result
                android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                    textToSpeech?.stop()
                    textToSpeech?.shutdown()
                    textToSpeech = null
                    isTtsReady = false
                    pendingSpeechText = null

                    // Release wake lock
                    wakeLock?.let {
                        if (it.isHeld) it.release()
                        wakeLock = null
                        Log.i(TAG, "🔋 WakeLock released")
                    }

                    pendingResult.finish()
                }, 10000) // 10 seconds
            } catch (e: Exception) {
                Log.e(TAG, "💥 Error in onReceive: ${e.message}")
                // Release wake lock on error
                wakeLock?.let {
                    if (it.isHeld) it.release()
                    wakeLock = null
                }
                pendingResult.finish()
            }
        }
    }
}
