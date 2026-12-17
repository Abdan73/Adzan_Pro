package com.adzanpro.adzan_pro

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import org.json.JSONArray

object NativeAdzanScheduler {
    const val CHANNEL = "com.adzanpro/native_adzan"
    private const val PREFS = "adzan_native_scheduler"
    private const val KEY_ALARMS = "alarms_json"
    private const val REQUEST_BASE = 50000

    fun schedule(context: Context, alarms: List<Map<String, Any?>>): Boolean {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        cancelAll(context)

        val array = JSONArray()
        var count = 0
        alarms.forEachIndexed { index, alarm ->
            val millis = (alarm["triggerAtMillis"] as? Number)?.toLong() ?: return@forEachIndexed
            if (millis <= System.currentTimeMillis()) return@forEachIndexed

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

            try {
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
                count++
            } catch (_: SecurityException) {
                try {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        millis,
                        pendingIntent
                    )
                } catch (_: Exception) {
                    // The app reports this as unavailable and asks the user for exact alarms.
                }
            }
        }

        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ALARMS, array.toString())
            .apply()
        return count > 0
    }

    fun rescheduleAfterBoot(context: Context): Boolean {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_ALARMS, null) ?: return false
        val array = JSONArray(raw)
        val alarms = mutableListOf<Map<String, Any?>>()
        for (i in 0 until array.length()) {
            val json = array.optJSONObject(i) ?: continue
            alarms.add(
                mapOf(
                    "triggerAtMillis" to json.optLong("triggerAtMillis"),
                    "title" to json.optString("title"),
                    "body" to json.optString("body"),
                    "prayer" to json.optString("prayer"),
                    "preWarning" to json.optBoolean("preWarning"),
                    "audioPath" to json.optString("audioPath").ifEmpty { null }
                )
            )
        }
        return schedule(context, alarms)
    }

    fun cancelAll(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until 300) {
            val intent = Intent(context, AdzanAlarmReceiver::class.java)
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                REQUEST_BASE + i,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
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
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:${context.packageName}")
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }
}
