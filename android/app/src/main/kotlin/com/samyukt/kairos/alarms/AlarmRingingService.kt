package com.samyukt.kairos.alarms

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.NotificationCompat
import com.samyukt.kairos.MainActivity
import com.samyukt.kairos.R

class AlarmRingingService : Service() {
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private val rampHandler = Handler(Looper.getMainLooper())
    private var rampRunnable: Runnable? = null

    private var currentAlarmId: String = ""
    private var currentLabel: String = "Alarm"
    private var currentTimeLabel: String = "00:00"
    private var currentSoundId: String = "default"
    private var currentVolumeRamp: Int = 0
    private var currentDismissal: String = "tap"
    private var currentVibrate: Boolean = true
    private var currentSnoozeMinutes: Int = 5

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_DISMISS -> {
                stopPlayback()
                AlarmBridge.clearPendingRing()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }

            ACTION_SNOOZE -> {
                stopPlayback()
                AlarmBridge.clearPendingRing()
                AlarmScheduler.scheduleSnooze(
                    context = this,
                    label = currentLabel,
                    soundId = currentSoundId,
                    volumeRampMinutes = currentVolumeRamp,
                    dismissal = currentDismissal,
                    snoozeMinutes = currentSnoozeMinutes,
                    vibrate = currentVibrate
                )
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }

            else -> {
                currentAlarmId = intent?.getStringExtra(AlarmScheduler.EXTRA_ALARM_ID) ?: ""
                currentLabel = intent?.getStringExtra(AlarmScheduler.EXTRA_LABEL) ?: "Alarm"
                currentTimeLabel = intent?.getStringExtra(AlarmScheduler.EXTRA_TIME_LABEL) ?: "00:00"
                currentSoundId = intent?.getStringExtra(AlarmScheduler.EXTRA_SOUND_ID) ?: "default"
                currentVolumeRamp = intent?.getIntExtra(AlarmScheduler.EXTRA_VOLUME_RAMP, 0) ?: 0
                currentDismissal = intent?.getStringExtra(AlarmScheduler.EXTRA_DISMISSAL) ?: "tap"
                currentVibrate = intent?.getBooleanExtra(AlarmScheduler.EXTRA_VIBRATE, true) ?: true
                currentSnoozeMinutes = intent?.getIntExtra(AlarmScheduler.EXTRA_SNOOZE_MINUTES, 5) ?: 5

                val launchUi = intent?.getBooleanExtra(EXTRA_LAUNCH_UI, false) ?: false

                ensureNotificationChannel()
                val fullScreenIntent = buildFullScreenIntent()
                val notification = buildAlarmNotification(fullScreenIntent)
                startForeground(NOTIFICATION_ID, notification)

                AlarmBridge.notifyRing(
                    alarmId = currentAlarmId,
                    label = currentLabel,
                    timeLabel = currentTimeLabel,
                    soundId = currentSoundId,
                    volumeRampMinutes = currentVolumeRamp,
                    dismissal = currentDismissal
                )

                if (launchUi) {
                    try {
                        startActivity(fullScreenIntent)
                    } catch (_: Exception) {
                        // On locked / restricted states, setFullScreenIntent handles display.
                    }
                }

                startPlayback(currentSoundId, currentVolumeRamp, currentVibrate)
                return START_STICKY
            }
        }
    }

    override fun onDestroy() {
        stopPlayback()
        super.onDestroy()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = manager.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Alarms",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Kairos exact alarm notifications"
                    setSound(null, null)
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 700, 500, 700, 500)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    setBypassDnd(true)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun buildFullScreenIntent(): Intent {
        return Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_FROM_ALARM_NOTIFICATION, true)
            putExtra(AlarmScheduler.EXTRA_ALARM_ID, currentAlarmId)
            putExtra(AlarmScheduler.EXTRA_LABEL, currentLabel)
            putExtra(AlarmScheduler.EXTRA_TIME_LABEL, currentTimeLabel)
            putExtra(AlarmScheduler.EXTRA_SOUND_ID, currentSoundId)
            putExtra(AlarmScheduler.EXTRA_VOLUME_RAMP, currentVolumeRamp)
            putExtra(AlarmScheduler.EXTRA_DISMISSAL, currentDismissal)
        }
    }

    private fun buildAlarmNotification(fullScreenIntent: Intent): Notification {
        val fullScreenPendingIntent = PendingIntent.getActivity(
            this,
            1001,
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val dismissIntent = PendingIntent.getService(
            this,
            1002,
            Intent(this, AlarmRingingService::class.java).apply { action = ACTION_DISMISS },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = PendingIntent.getService(
            this,
            1003,
            Intent(this, AlarmRingingService::class.java).apply { action = ACTION_SNOOZE },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val largeIcon = BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher)

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_kairos)
            .setLargeIcon(largeIcon)
            .setColor(0xFFC85A32.toInt())
            .setContentTitle(currentTimeLabel)
            .setContentText(currentLabel)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setVibrate(longArrayOf(0, 700, 500, 700, 500))
            .setFullScreenIntent(fullScreenPendingIntent, true)
            .setContentIntent(fullScreenPendingIntent)
            .addAction(0, "Dismiss", dismissIntent)
            .addAction(0, "Snooze ${currentSnoozeMinutes}m", snoozeIntent)
            .build()
    }

    private fun startPlayback(soundId: String, volumeRampMinutes: Int, vibrate: Boolean) {
        stopPlayback()
        if (vibrate) {
            startVibration()
        }

        val uri = AlarmScheduler.getSoundUri(this, soundId) ?: return
        try {
            val player = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setDataSource(applicationContext, uri)
                isLooping = true
                prepare()
            }

            if (volumeRampMinutes > 0) {
                player.setVolume(0.1f, 0.1f)
                val totalSteps = 20
                val stepMs = (volumeRampMinutes * 60_000L) / totalSteps
                var step = 1
                val runnable = object : Runnable {
                    override fun run() {
                        val mp = mediaPlayer ?: return
                        val vol = (0.1f + 0.9f * (step.toFloat() / totalSteps)).coerceIn(0.1f, 1.0f)
                        try {
                            mp.setVolume(vol, vol)
                        } catch (_: Exception) {
                            return
                        }
                        if (step < totalSteps) {
                            step++
                            rampHandler.postDelayed(this, stepMs)
                        }
                    }
                }
                rampRunnable = runnable
                rampHandler.postDelayed(runnable, stepMs)
            } else {
                player.setVolume(1.0f, 1.0f)
            }

            player.start()
            mediaPlayer = player
        } catch (_: Exception) {
            // Vibration still runs if ringtone fails to load.
        }
    }

    private fun startVibration() {
        val pattern = longArrayOf(0, 700, 300, 700, 300, 700, 300)
        val vib: Vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
            vm.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        vibrator = vib

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            // API 33+: VibrationAttributes.USAGE_ALARM bypasses silent/DND on Xiaomi & Samsung
            val effect = VibrationEffect.createWaveform(pattern, 0) // repeat from index 0
            val attrs = VibrationAttributes.Builder()
                .setUsage(VibrationAttributes.USAGE_ALARM)
                .build()
            vib.vibrate(effect, attrs)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val effect = VibrationEffect.createWaveform(pattern, 0)
            val audioAttrs = android.media.AudioAttributes.Builder()
                .setUsage(android.media.AudioAttributes.USAGE_ALARM)
                .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            vib.vibrate(effect, audioAttrs)
        } else {
            @Suppress("DEPRECATION")
            vib.vibrate(pattern, 0)
        }
    }

    private fun stopPlayback() {
        rampRunnable?.let { rampHandler.removeCallbacks(it) }
        rampRunnable = null
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        vibrator = null
    }

    companion object {
        const val CHANNEL_ID = "kairos_alarms"
        const val NOTIFICATION_ID = 42001
        const val ACTION_START_RINGING = "com.samyukt.kairos.START_RINGING"
        const val ACTION_DISMISS = "com.samyukt.kairos.DISMISS_ALARM"
        const val ACTION_SNOOZE = "com.samyukt.kairos.SNOOZE_ALARM"
        const val EXTRA_FROM_ALARM_NOTIFICATION = "fromAlarmNotification"
        const val EXTRA_LAUNCH_UI = "launchUi"
    }
}
