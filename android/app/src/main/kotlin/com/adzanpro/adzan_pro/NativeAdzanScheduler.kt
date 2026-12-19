package com.adzanpro.adzan_pro

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import org.json.JSONArray
import kotlin.math.max

object NativeAdzanScheduler {
    const val CHANNEL = "com.adzanpro/native_adzan"
    private const val PREFS = "adzan_native_scheduler"
    private const val KEY_ALARMS = "alarms_json"
    private const val KEY_ALARM_COUNT = "alarms_count"
    private const val KEY_ENABLED = "alarms_master_enabled"
    private const val REQUEST_BASE = 50000

    fun schedule(context: Context, alarms: List<Map<String, Any?>>): Map<String, Any> {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        cancelAll(context, clearSaved = false)

        val showAppIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val showAppPending = PendingIntent.getActivity(
            context,
            49999,
            showAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val array = JSONArray()
        var count = 0
        var exactCount = 0
        var fallbackCount = 0
        val now = System.currentTimeMillis()

        alarms.forEachIndexed { index, alarm ->
            val millis = (alarm["triggerAtMillis"] as? Number)?.toLong() ?: return@forEachIndexed
            if (millis <= now) return@forEachIndexed

            val title = alarm["title"]?.toString() ?: "Waktu Sholat"
            val body = alarm["body"]?.toString() ?: ""
            val prayer = alarm["prayer"]?.toString() ?: ""
            val preWarning = alarm["preWarning"] as? Boolean ?: false
            val audioPath = alarm["audioPath"]?.toString()

            val json = org.json.JSONObject()
            json.put("triggerAtMillis", millis)
            json.put("title", title)
            json.put("body", body)
            json.put("prayer", prayer)
            json.put("preWarning", preWarning)
            if (!audioPath.isNullOrBlank()) json.put("audioPath", audioPath)
            array.put(json)

            val intent = Intent(context, AdzanAlarmReceiver::class.java).apply {
                putExtra("title", title)
                putExtra("body", body)
                putExtra("prayer", prayer)
                putExtra("preWarning", preWarning)
                putExtra("audioPath", audioPath)
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                REQUEST_BASE + index,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val scheduledMode = scheduleSingleAlarm(
                alarmManager = alarmManager,
                millis = millis,
                pendingIntent = pendingIntent,
                showAppPending = showAppPending,
                useAlarmClock = !preWarning
            )
            if (scheduledMode != ScheduleMode.FAILED) count++
            if (scheduledMode == ScheduleMode.EXACT) exactCount++
            if (scheduledMode == ScheduleMode.FALLBACK) fallbackCount++
        }

        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ALARMS, array.toString())
            .putInt(KEY_ALARM_COUNT, max(alarms.size, 300))
            .putBoolean(KEY_ENABLED, true)
            .apply()
        return mapOf(
            "scheduledCount" to count,
            "exactCount" to exactCount,
            "fallbackCount" to fallbackCount,
            "exactPermission" to canScheduleExactAlarms(context)
        )
    }

    private fun scheduleSingleAlarm(
        alarmManager: AlarmManager,
        millis: Long,
        pendingIntent: PendingIntent,
        showAppPending: PendingIntent,
        useAlarmClock: Boolean
    ): ScheduleMode {
        if (!canScheduleExactAlarms(alarmManager)) {
            return scheduleFallbackAlarm(alarmManager, millis, pendingIntent)
        }
        try {
            if (useAlarmClock && Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val info = AlarmManager.AlarmClockInfo(millis, showAppPending)
                alarmManager.setAlarmClock(info, pendingIntent)
                return ScheduleMode.EXACT
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    millis,
                    pendingIntent
                )
            } else {
                alarmManager.setExact(
                    AlarmManager.RTC_WAKEUP,
                    millis,
                    pendingIntent
                )
            }
            return ScheduleMode.EXACT
        } catch (_: SecurityException) {
            return scheduleFallbackAlarm(alarmManager, millis, pendingIntent)
        } catch (_: Exception) {
            return ScheduleMode.FAILED
        }
    }

    private fun scheduleFallbackAlarm(
        alarmManager: AlarmManager,
        millis: Long,
        pendingIntent: PendingIntent
    ): ScheduleMode {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    millis,
                    pendingIntent
                )
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, millis, pendingIntent)
            }
            ScheduleMode.FALLBACK
        } catch (_: Exception) {
            ScheduleMode.FAILED
        }
    }

    fun canScheduleExactAlarms(context: Context): Boolean {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return canScheduleExactAlarms(alarmManager)
    }

    private fun canScheduleExactAlarms(alarmManager: AlarmManager): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return try {
            alarmManager.canScheduleExactAlarms()
        } catch (_: Exception) {
            false
        }
    }

    fun getCapabilities(context: Context): Map<String, Boolean> {
        val powerManager = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        val fullScreenIntent = if (Build.VERSION.SDK_INT >= 34) {
            notificationManager.canUseFullScreenIntent()
        } else {
            true
        }
        return mapOf(
            "exactAlarms" to canScheduleExactAlarms(context),
            "batteryOptimized" to (
                Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                    powerManager.isIgnoringBatteryOptimizations(context.packageName)
                ),
            "dndAccess" to (
                Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                    notificationManager.isNotificationPolicyAccessGranted
                ),
            "fullScreenIntent" to fullScreenIntent
        )
    }

    fun rescheduleAfterBoot(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return false
        val raw = prefs.getString(KEY_ALARMS, null) ?: return false
        val array = JSONArray(raw)
        val alarms = mutableListOf<Map<String, Any?>>()
        val now = System.currentTimeMillis()
        for (i in 0 until array.length()) {
            val json = array.optJSONObject(i) ?: continue
            val millis = json.optLong("triggerAtMillis")
            if (millis <= now) continue
            alarms.add(
                mapOf(
                    "triggerAtMillis" to millis,
                    "title" to json.optString("title"),
                    "body" to json.optString("body"),
                    "prayer" to json.optString("prayer"),
                    "preWarning" to json.optBoolean("preWarning"),
                    "audioPath" to json.optString("audioPath").ifEmpty { null }
                )
            )
        }
        if (alarms.isEmpty()) return false
        val result = schedule(context, alarms)
        return (result["scheduledCount"] as? Int ?: 0) > 0
    }

    fun cancelAll(context: Context, clearSaved: Boolean = true) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val maxCount = max(300, prefs.getInt(KEY_ALARM_COUNT, 300))
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until maxCount) {
            val intent = Intent(context, AdzanAlarmReceiver::class.java)
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                REQUEST_BASE + i,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (pendingIntent != null) {
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
        }
        if (clearSaved) {
            prefs.edit()
                .remove(KEY_ALARMS)
                .putInt(KEY_ALARM_COUNT, 0)
                .putBoolean(KEY_ENABLED, false)
                .apply()
        }
    }

    fun openExactAlarmSettings(context: Context) {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        }
        context.startActivity(intent)
    }

    fun openBatteryOptimizationSettings(context: Context) {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        }
        context.startActivity(intent)
    }

    fun openDndSettings(context: Context) {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        }
        context.startActivity(intent)
    }

    fun openFullScreenIntentSettings(context: Context) {
        val intent = if (Build.VERSION.SDK_INT >= 34) {
            Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
        }
        context.startActivity(intent)
    }

    private enum class ScheduleMode {
        EXACT,
        FALLBACK,
        FAILED
    }
}
