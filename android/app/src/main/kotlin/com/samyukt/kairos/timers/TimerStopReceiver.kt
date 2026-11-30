package com.samyukt.kairos.timers

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Dismisses timer-finished notification; +1 min reschedules the OS alarm. */
class TimerStopReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val notifId = intent.getIntExtra(TimerReceiver.EXTRA_NOTIF_ID, -1)
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (notifId != -1) nm.cancel(notifId)
        if (intent.action == ACTION_ADD_MINUTE) {
            val timerId = intent.getStringExtra(TimerReceiver.EXTRA_TIMER_ID) ?: return
            val label = intent.getStringExtra(TimerReceiver.EXTRA_LABEL) ?: "Timer"
            TimerScheduler.schedule(
                context = context,
                timerId = timerId,
                label = label,
                endTimeEpochMs = System.currentTimeMillis() + 60_000L
            )
        }
    }

    companion object {
        const val ACTION_ADD_MINUTE = "com.samyukt.kairos.TIMER_ADD_MINUTE"
    }
}
