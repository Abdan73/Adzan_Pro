package com.adzanpro.adzan_pro

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.view.KeyEvent
import android.content.Intent

class MainActivity : FlutterActivity() {
    private var nativeAdzanChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        nativeAdzanChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NativeAdzanScheduler.CHANNEL
        )
        nativeAdzanChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "scheduleAlarms" -> {
                    val alarms = call.argument<List<Map<String, Any?>>>("alarms")
                    val ok = NativeAdzanScheduler.schedule(this, alarms ?: emptyList())
                    result.success(ok)
                }
                "cancelAlarms" -> {
                    NativeAdzanScheduler.cancelAll(this)
                    result.success(true)
                }
                "stopAdzan" -> {
                    val intent = android.content.Intent(
                        this,
                        AdzanPlayerService::class.java
                    ).apply {
                        action = AdzanPlayerService.ACTION_STOP
                    }
                    startService(intent)
                    result.success(true)
                }
                "openBatteryOptimizationSettings" -> {
                    NativeAdzanScheduler.openBatteryOptimizationSettings(this)
                    result.success(true)
                }
                "openExactAlarmSettings" -> {
                    NativeAdzanScheduler.openExactAlarmSettings(this)
                    result.success(true)
                }
                "scheduleSimulation" -> {
                    val millis = (call.argument<Number>("triggerAtMillis"))?.toLong()
                        ?: (System.currentTimeMillis() + 5000)
                    val title = call.argument<String>("title") ?: "Simulasi Adzan"
                    val body = call.argument<String>("body") ?: ""
                    val alarms = listOf(
                        mapOf(
                            "triggerAtMillis" to millis,
                            "title" to title,
                            "body" to body,
                            "prayer" to "Simulasi",
                            "preWarning" to false,
                            "audioPath" to call.argument<String>("audioPath")
                        )
                    )
                    result.success(NativeAdzanScheduler.schedule(this, alarms))
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            keyCode == KeyEvent.KEYCODE_VOLUME_DOWN
        ) {
            nativeAdzanChannel?.invokeMethod("stopAdzanFromVolumeKey", null)

            val intent = Intent(this, AdzanPlayerService::class.java).apply {
                action = AdzanPlayerService.ACTION_STOP
            }
            startService(intent)
        }
        return super.onKeyDown(keyCode, event)
    }
}
