package com.youssef.islamic_app

import android.content.Context
import android.media.AudioManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity: FlutterActivity() {
    private val TIMEZONE_CHANNEL = "com.youssef.islamic_app/timezone"
    private val AUTOSCHEDULE_CHANNEL = "com.youssef.islamic_app/autoschedule"
    private val PRAYER_REMINDER_CHANNEL = "com.youssef.islamic_app/prayer_reminder"
    private val AUDIO_CONTROL_CHANNEL = "com.youssef.islamic_app/audio_control"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Audio Control channel (for muting recognizer start/stop beeps)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CONTROL_CHANNEL).setMethodCallHandler { call, result ->
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            when (call.method) {
                "muteRecognizerSound" -> {
                    try {
                        audioManager?.let { am ->
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                am.adjustStreamVolume(AudioManager.STREAM_SYSTEM, AudioManager.ADJUST_MUTE, 0)
                            } else {
                                @Suppress("DEPRECATION")
                                am.setStreamMute(AudioManager.STREAM_SYSTEM, true)
                            }
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        println("Error muting recognizer sound: ${e.message}")
                        result.success(false)
                    }
                }
                "unmuteRecognizerSound" -> {
                    try {
                        audioManager?.let { am ->
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                am.adjustStreamVolume(AudioManager.STREAM_SYSTEM, AudioManager.ADJUST_UNMUTE, 0)
                            } else {
                                @Suppress("DEPRECATION")
                                am.setStreamMute(AudioManager.STREAM_SYSTEM, false)
                            }
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        println("Error unmuting recognizer sound: ${e.message}")
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // Timezone channel - FIXED: Changed from timezone to timezone to match Flutter code
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TIMEZONE_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getTimezone") {
                try {
                    val timeZone = TimeZone.getDefault().id
                    println("🌍 [MainActivity] getTimezone called, returning: $timeZone")
                    result.success(timeZone)
                } catch (e: Exception) {
                    println("❌ [MainActivity] Error getting timezone: ${e.message}")
                    result.error("TIMEZONE_ERROR", e.message, null)
                }
            } else {
                println("⚠️ [MainActivity] Unknown method: ${call.method}")
                result.notImplemented()
            }
        }

        // Auto-schedule channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUTOSCHEDULE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAutoSchedule" -> {
                    try {
                        val triggerTime = call.argument<Long>("triggerTime")
                        val prayerName = call.argument<String>("prayerName")
                        if (triggerTime != null && prayerName != null) {
                            AutoScheduleReceiver.scheduleNextAutoSchedule(this, triggerTime, prayerName)
                            result.success(null)
                        } else {
                            result.error("INVALID_ARGUMENT", "Trigger time and prayer name are required", null)
                        }
                    } catch (e: Exception) {
                        result.error("SCHEDULE_ERROR", e.message, null)
                    }
                }
                "cancelAutoSchedule" -> {
                    try {
                        AutoScheduleReceiver.cancelAutoSchedule(this)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("CANCEL_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // Prayer Reminder channel (Native TTS)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRAYER_REMINDER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "schedulePrayerReminder" -> {
                    try {
                        val triggerTime = call.argument<Long>("triggerTime")
                        val prayerName = call.argument<String>("prayerName")
                        val prayerNameArabic = call.argument<String>("prayerNameArabic") ?: prayerName
                        val isEnglish = call.argument<Boolean>("isEnglish") ?: true
                        
                        if (triggerTime != null && prayerName != null) {
                            PrayerReminderReceiver.schedulePrayerReminder(
                                this, 
                                triggerTime, 
                                prayerName, 
                                prayerNameArabic ?: prayerName, 
                                isEnglish
                            )
                            result.success(null)
                        } else {
                            result.error("INVALID_ARGUMENT", "Trigger time and prayer name are required", null)
                        }
                    } catch (e: Exception) {
                        result.error("SCHEDULE_ERROR", e.message, null)
                    }
                }
                "cancelPrayerReminder" -> {
                    try {
                        val prayerName = call.argument<String>("prayerName")
                        if (prayerName != null) {
                            PrayerReminderReceiver.cancelPrayerReminder(this, prayerName)
                        }
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("CANCEL_ERROR", e.message, null)
                    }
                }
                "cancelAllPrayerReminders" -> {
                    try {
                        PrayerReminderReceiver.cancelAllPrayerReminders(this)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("CANCEL_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        
        println("✅ [MainActivity] Method channels configured successfully")
        println("📡 [MainActivity] Timezone channel: $TIMEZONE_CHANNEL")
        println("📡 [MainActivity] Autoschedule channel: $AUTOSCHEDULE_CHANNEL")
        println("📡 [MainActivity] Prayer Reminder channel: $PRAYER_REMINDER_CHANNEL")
    }
}