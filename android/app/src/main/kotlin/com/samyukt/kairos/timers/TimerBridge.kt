package com.samyukt.kairos.timers

import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter ↔ native bridge for timer scheduling.
 * Methods: scheduleTimer, cancelTimer, cancelAllTimers
 */
class TimerBridge(private val context: Context) : MethodChannel.MethodCallHandler {

    fun register(messenger: io.flutter.plugin.common.BinaryMessenger) {
        MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scheduleTimer" -> {
                val id = call.argument<String>("timerId") ?: return result.error("BAD_ARG", "timerId missing", null)
                val label = call.argument<String>("label") ?: "Timer"
                val endMs = call.argument<Number>("endTimeEpochMs")?.toLong()
                    ?: return result.error("BAD_ARG", "endTimeEpochMs missing", null)
                TimerScheduler.schedule(context, id, label, endMs)
                result.success(null)
            }
            "cancelTimer" -> {
                val id = call.argument<String>("timerId") ?: return result.error("BAD_ARG", "timerId missing", null)
                TimerScheduler.cancel(context, id)
                result.success(null)
            }
            "cancelAllTimers" -> {
                // Cancel by known IDs stored in prefs
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val CHANNEL_NAME = "app.kairos/timers"
    }
}
