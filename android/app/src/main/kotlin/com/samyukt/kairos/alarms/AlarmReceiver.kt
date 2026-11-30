package com.samyukt.kairos.alarms

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import androidx.core.content.ContextCompat

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_ALARM_TRIGGERED -> {
                val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                val wakeLock = pm.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "kairos:AlarmWakeLock"
                ).apply {
                    acquire(10_000L)
                }

                try {
                    val alarmId = intent.getStringExtra(AlarmScheduler.EXTRA_ALARM_ID) ?: ""
                    val serviceIntent = Intent(context, AlarmRingingService::class.java).apply {
                        action = AlarmRingingService.ACTION_START_RINGING
                        putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
                        putExtra(
                            AlarmScheduler.EXTRA_LABEL,
                            intent.getStringExtra(AlarmScheduler.EXTRA_LABEL) ?: "Alarm"
                        )
                        putExtra(
                            AlarmScheduler.EXTRA_TIME_LABEL,
                            intent.getStringExtra(AlarmScheduler.EXTRA_TIME_LABEL) ?: "00:00"
                        )
                        putExtra(
                            AlarmScheduler.EXTRA_SOUND_ID,
                            intent.getStringExtra(AlarmScheduler.EXTRA_SOUND_ID) ?: "default"
                        )
                        putExtra(
                            AlarmScheduler.EXTRA_VOLUME_RAMP,
                            intent.getIntExtra(AlarmScheduler.EXTRA_VOLUME_RAMP, 0)
                        )
                        putExtra(
                            AlarmScheduler.EXTRA_DISMISSAL,
                            intent.getStringExtra(AlarmScheduler.EXTRA_DISMISSAL) ?: "tap"
                        )
                        putExtra(
                            AlarmScheduler.EXTRA_VIBRATE,
                            intent.getBooleanExtra(AlarmScheduler.EXTRA_VIBRATE, true)
                        )
                        putExtra(AlarmRingingService.EXTRA_LAUNCH_UI, true)
                    }
                    ContextCompat.startForegroundService(context, serviceIntent)
                    if (alarmId.isNotEmpty() && !alarmId.startsWith("snooze_")) {
                        AlarmScheduler.markOneOffFired(context, alarmId)
                    }
                } finally {
                    if (wakeLock.isHeld) {
                        wakeLock.release()
                    }
                }
            }

            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> {
                AlarmScheduler.scheduleAll(context)
            }
        }
    }

    companion object {
        const val ACTION_ALARM_TRIGGERED = "com.samyukt.kairos.ALARM_TRIGGERED"
    }
}
