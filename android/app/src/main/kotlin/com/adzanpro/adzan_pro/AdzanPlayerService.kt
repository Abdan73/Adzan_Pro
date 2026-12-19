package com.adzanpro.adzan_pro

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import java.io.File

class AdzanPlayerService : Service() {
    companion object {
        const val ACTION_PLAY = "com.adzanpro.action.PLAY_ADZAN"
        const val ACTION_STOP = "com.adzanpro.action.STOP_ADZAN"
        private const val CHANNEL_ID = "adzan_native_playback_v3"
        private const val NOTIFICATION_ID = 9001
    }

    private var player: MediaPlayer? = null
    private var audioManager: AudioManager? = null
    private var audioFocusRequest: AudioFocusRequest? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()
        audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopPlayer()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        val title = intent?.getStringExtra("title") ?: "Waktu Sholat"
        val body = intent?.getStringExtra("body") ?: ""
        val customPath = intent?.getStringExtra("audioPath")
        val isPreWarning = intent?.getBooleanExtra("preWarning", false) ?: false

        startForeground(NOTIFICATION_ID, buildNotification(title, body, isPreWarning))

        stopPlayer()
        val attributes = buildAudioAttributes(isPreWarning)
        requestAlarmAudioFocus(attributes)

        player = createPreparedPlayer(customPath, isPreWarning, attributes)
        if (player == null) {
            val fallbackRes = if (isPreWarning) R.raw.pre_warning else R.raw.adzan_mekkah
            player = createPlayerFromRaw(fallbackRes, attributes)
        }

        if (player == null) {
            abandonAlarmAudioFocus()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        player?.setOnCompletionListener {
            stopPlayer()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
        player?.setOnErrorListener { _, _, _ ->
            stopPlayer()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            true
        }
        player?.start()

        return START_NOT_STICKY
    }

    private fun buildAudioAttributes(isPreWarning: Boolean): AudioAttributes {
        return AudioAttributes.Builder()
            .setUsage(
                if (isPreWarning) AudioAttributes.USAGE_NOTIFICATION
                else AudioAttributes.USAGE_ALARM
            )
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }

    private fun createPreparedPlayer(
        customPath: String?,
        isPreWarning: Boolean,
        attributes: AudioAttributes
    ): MediaPlayer? {
        try {
            if (customPath?.startsWith("preset:") == true) {
                val resourceName = customPath.removePrefix("preset:")
                val resourceId = resources.getIdentifier(resourceName, "raw", packageName)
                if (resourceId != 0) {
                    return createPlayerFromRaw(resourceId, attributes)
                }
            } else if (!customPath.isNullOrBlank() && File(customPath).exists()) {
                return MediaPlayer().apply {
                    setAudioAttributes(attributes)
                    setDataSource(customPath)
                    isLooping = false
                    prepare()
                    setVolume(1f, 1f)
                }
            } else if (isPreWarning) {
                return createPlayerFromRaw(R.raw.pre_warning, attributes)
            }
        } catch (_: Exception) {
        }
        return null
    }

    private fun createPlayerFromRaw(resId: Int, attributes: AudioAttributes): MediaPlayer? {
        return try {
            val afd = resources.openRawResourceFd(resId) ?: return null
            MediaPlayer().apply {
                setAudioAttributes(attributes)
                setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()
                isLooping = false
                prepare()
                setVolume(1f, 1f)
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun requestAlarmAudioFocus(attributes: AudioAttributes) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attributes)
                .setAcceptsDelayedFocusGain(false)
                .build()
            audioFocusRequest = request
            audioManager?.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audioManager?.requestAudioFocus(
                null,
                AudioManager.STREAM_ALARM,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT
            )
        }
    }

    private fun abandonAlarmAudioFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            audioFocusRequest?.let { audioManager?.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            audioManager?.abandonAudioFocus(null)
        }
        audioFocusRequest = null
    }

    private fun stopPlayer() {
        try {
            player?.stop()
        } catch (_: Exception) {
        }
        try {
            player?.release()
        } catch (_: Exception) {
        }
        player = null
        abandonAlarmAudioFocus()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Pemutar Adzan AdzanPro",
                NotificationManager.IMPORTANCE_MAX
            ).apply {
                description = "Pemutar audio adzan native saat masuk waktu sholat"
                setSound(null, buildChannelAudioAttributes())
                setBypassDnd(true)
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }

    }

    private fun buildChannelAudioAttributes(): AudioAttributes {
        return AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }

    private fun buildNotification(
        title: String,
        body: String,
        isPreWarning: Boolean
    ): Notification {
        val stopIntent = Intent(this, AdzanPlayerService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getService(
            this,
            9101,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            9102,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(openPending)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setFullScreenIntent(openPending, true)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(
                0,
                if (isPreWarning) "Tutup Pengingat" else "Hentikan Adzan",
                stopPending
            )
            .build()
    }

    override fun onDestroy() {
        stopPlayer()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
