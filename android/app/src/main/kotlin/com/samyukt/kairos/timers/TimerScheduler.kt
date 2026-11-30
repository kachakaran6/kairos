package com.samyukt.kairos.timers

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Schedules and cancels OS-level exact alarms for Kairos timers.
 * Uses setAlarmClock on API 21+, with setExactAndAllowWhileIdle as fallback.
 * The alarm fires TimerReceiver even when the app is killed.
 */
object TimerScheduler {

    fun schedule(context: Context, timerId: String, label: String, endTimeEpochMs: Long) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = buildIntent(context, timerId, label)
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode(timerId),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        try {
            am.setAlarmClock(AlarmManager.AlarmClockInfo(endTimeEpochMs, pi), pi)
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endTimeEpochMs, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, endTimeEpochMs, pi)
            }
        }
    }

    fun cancel(context: Context, timerId: String) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            context,
            requestCode(timerId),
            buildIntent(context, timerId, ""),
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        ) ?: return
        am.cancel(pi)
        pi.cancel()
    }

    private fun buildIntent(context: Context, timerId: String, label: String) =
        Intent(context, TimerReceiver::class.java).apply {
            action = TimerReceiver.ACTION_TIMER_FINISHED
            putExtra(TimerReceiver.EXTRA_TIMER_ID, timerId)
            putExtra(TimerReceiver.EXTRA_LABEL, label)
        }

    private fun requestCode(timerId: String) = 60000 + timerId.hashCode() % 10000
}
