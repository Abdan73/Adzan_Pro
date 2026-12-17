package com.adzanpro.adzan_pro

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager

class AdzanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val wakeLock = (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "AdzanPro::NativeAlarm")
        wakeLock.acquire(60_000)

        val serviceIntent = Intent(context, AdzanPlayerService::class.java).apply {
            putExtras(intent)
            action = AdzanPlayerService.ACTION_PLAY
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.startForegroundService(serviceIntent)
        } else {
            context.startService(serviceIntent)
        }

        try {
            wakeLock.release()
        } catch (_: Exception) {
        }
    }
}
