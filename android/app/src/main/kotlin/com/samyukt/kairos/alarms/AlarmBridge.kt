package com.samyukt.kairos.alarms

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.sqrt

class AlarmBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val context: Context = activity.applicationContext
    private var channel: MethodChannel? = null
    private var shakeChannel: EventChannel? = null
    private var previewPlayer: MediaPlayer? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private var shakeListener: SensorEventListener? = null

    fun register(messenger: BinaryMessenger) {
        val ch = MethodChannel(messenger, CHANNEL_NAME)
        ch.setMethodCallHandler(this)
        channel = ch

        val sc = EventChannel(messenger, SHAKE_CHANNEL_NAME)
        sc.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                startShakeStream(events)
            }

            override fun onCancel(arguments: Any?) {
                stopShakeStream()
            }
        })
        shakeChannel = sc
        activeBridge = this
    }

    fun unregister() {
        stopPreview()
        stopShakeStream()
        channel?.setMethodCallHandler(null)
        shakeChannel?.setStreamHandler(null)
        channel = null
        shakeChannel = null
        if (activeBridge == this) {
            activeBridge = null
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST_PICK_AUDIO) return false
        val pending = pendingPickResult
        pendingPickResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            pending?.success(null)
            return true
        }
        val uri = data.data!!
        try {
            context.contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
        } catch (_: Exception) {}
        val name = resolveDisplayName(uri)
        pending?.success(mapOf("id" to uri.toString(), "name" to name))
        return true
    }

    private fun resolveDisplayName(uri: Uri): String {
        try {
            context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) {
                    val raw = cursor.getString(idx)
                    if (!raw.isNullOrBlank()) return raw.substringBeforeLast('.')
                }
            }
        } catch (_: Exception) {}
        return "Custom Sound"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "syncAlarms" -> {
                @Suppress("UNCHECKED_CAST")
                val alarms = call.argument<List<Map<String, Any?>>>("alarms") ?: emptyList()
                AlarmScheduler.syncAlarms(context, alarms)
                result.success(null)
            }

            "getAvailableSounds" -> result.success(loadAvailableSounds())

            "pickCustomSound" -> {
                pendingPickResult?.success(null)
                pendingPickResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "audio/*"
                    addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                    )
                }
                activity.startActivityForResult(intent, REQUEST_PICK_AUDIO)
            }

            "previewSound" -> {
                val soundId = call.argument<String>("soundId") ?: "default"
                previewSound(soundId)
                result.success(null)
            }

            "stopPreview" -> {
                stopPreview()
                result.success(null)
            }

            "testVibration" -> {
                testVibration()
                result.success(null)
            }

            "startRinging" -> {
                val alarmId = call.argument<String>("alarmId") ?: "preview"
                val label = call.argument<String>("label") ?: "Alarm"
                val timeLabel = call.argument<String>("timeLabel") ?: "00:00"
                val soundId = call.argument<String>("soundId") ?: "default"
                val volumeRamp = call.argument<Int>("volumeRampMinutes") ?: 0
                val vibrate = call.argument<Boolean>("vibrate") ?: true
                val serviceIntent = Intent(context, AlarmRingingService::class.java).apply {
                    action = AlarmRingingService.ACTION_START_RINGING
                    putExtra(AlarmScheduler.EXTRA_ALARM_ID, alarmId)
                    putExtra(AlarmScheduler.EXTRA_LABEL, label)
                    putExtra(AlarmScheduler.EXTRA_TIME_LABEL, timeLabel)
                    putExtra(AlarmScheduler.EXTRA_SOUND_ID, soundId)
                    putExtra(AlarmScheduler.EXTRA_VOLUME_RAMP, volumeRamp)
                    putExtra(AlarmScheduler.EXTRA_VIBRATE, vibrate)
                }
                ContextCompat.startForegroundService(context, serviceIntent)
                result.success(null)
            }

            "stopRinging" -> {
                val dismissIntent = Intent(context, AlarmRingingService::class.java).apply {
                    action = AlarmRingingService.ACTION_DISMISS
                }
                context.startService(dismissIntent)
                result.success(null)
            }

            "consumePendingRing" -> {
                val pending = pendingRingPayload
                pendingRingPayload = null
                result.success(pending)
            }

            "requestPermissions" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val granted = ContextCompat.checkSelfPermission(
                        context,
                        Manifest.permission.POST_NOTIFICATIONS
                    ) == PackageManager.PERMISSION_GRANTED
                    if (!granted) {
                        ActivityCompat.requestPermissions(
                            activity,
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            4201
                        )
                    }
                }
                result.success(null)
            }

            "getReliabilityStatus" -> result.success(buildReliabilityStatus())

            "openReliabilitySetting" -> {
                val key = call.argument<String>("key") ?: "appInfo"
                openSetting(key)
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun buildReliabilityStatus(): Map<String, Any> {
        val notificationsEnabled = NotificationManagerCompat.from(context).areNotificationsEnabled()
        val exactAlarmsAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
        } else {
            true
        }
        val fullScreenAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).canUseFullScreenIntent()
        } else {
            true
        }
        val ignoringBattery = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            (context.getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(context.packageName)
        } else {
            true
        }
        return mapOf(
            "notificationsEnabled" to notificationsEnabled,
            "exactAlarmsAllowed" to exactAlarmsAllowed,
            "fullScreenIntentAllowed" to fullScreenAllowed,
            "ignoringBatteryOptimizations" to ignoringBattery,
            "manufacturer" to (Build.MANUFACTURER ?: "")
        )
    }

    private fun openSetting(key: String) {
        val pkgUri = Uri.parse("package:${context.packageName}")
        val intent = when (key) {
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            }
            "exactAlarms" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, pkgUri)
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkgUri)
            }
            "fullScreenIntent" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, pkgUri)
            } else {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                }
            }
            "batteryOptimization" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkgUri)
        }.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            context.startActivity(intent)
        } catch (_: Exception) {
            context.startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkgUri).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            )
        }
    }

    private fun startShakeStream(events: EventChannel.EventSink?) {
        stopShakeStream()
        if (events == null) return
        val sm = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        val accel = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                val x = event.values[0]
                val y = event.values[1]
                val z = event.values[2]
                val g = sqrt((x * x + y * y + z * z).toDouble()) / SensorManager.GRAVITY_EARTH
                val delta = kotlin.math.abs(g - 1.0)
                events.success(delta)
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
        shakeListener = listener
        sm.registerListener(listener, accel, SensorManager.SENSOR_DELAY_UI)
    }

    private fun stopShakeStream() {
        val listener = shakeListener ?: return
        shakeListener = null
        val sm = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        sm.unregisterListener(listener)
    }

    private fun loadAvailableSounds(): List<Map<String, String>> {
        val list = mutableListOf(mapOf("id" to "default", "name" to "Default Alarm"))
        try {
            val manager = RingtoneManager(context).apply { setType(RingtoneManager.TYPE_ALARM) }
            val cursor = manager.cursor
            val seenNames = mutableSetOf("Default Alarm")
            while (cursor.moveToNext()) {
                val title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX) ?: continue
                val uri = manager.getRingtoneUri(cursor.position)?.toString() ?: continue
                if (seenNames.add(title)) list.add(mapOf("id" to uri, "name" to title))
            }
        } catch (_: Exception) {}
        list.add(mapOf("id" to "silent", "name" to "Silent (Vibrate Only)"))
        return list
    }

    private fun previewSound(soundId: String) {
        stopPreview()
        val uri = AlarmScheduler.getSoundUri(context, soundId) ?: return
        try {
            previewPlayer = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build()
                )
                setDataSource(context.applicationContext, uri)
                isLooping = true
                prepare()
                start()
            }
        } catch (_: Exception) {
            previewPlayer = null
        }
    }

    private fun stopPreview() {
        try { previewPlayer?.stop() } catch (_: Exception) {}
        try { previewPlayer?.release() } catch (_: Exception) {}
        previewPlayer = null
    }

    private fun testVibration() {
        val pattern = longArrayOf(0, 700, 500, 700, 500, 700, 500)
        val vib: Vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        try { vib.cancel() } catch (_: Exception) {}
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val effect = VibrationEffect.createWaveform(pattern, -1)
            val attrs = android.os.VibrationAttributes.Builder()
                .setUsage(android.os.VibrationAttributes.USAGE_ALARM)
                .build()
            vib.vibrate(effect, attrs)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val effect = VibrationEffect.createWaveform(pattern, -1)
            val audioAttrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            @Suppress("DEPRECATION")
            vib.vibrate(effect, audioAttrs)
        } else {
            @Suppress("DEPRECATION")
            vib.vibrate(pattern, -1)
        }
    }

    companion object {
        private const val CHANNEL_NAME = "app.kairos/alarms"
        private const val SHAKE_CHANNEL_NAME = "app.kairos/shake"
        private const val REQUEST_PICK_AUDIO = 4202
        private var activeBridge: AlarmBridge? = null
        private var pendingRingPayload: Map<String, Any?>? = null

        fun handleIntent(intent: Intent?) {
            if (intent?.getBooleanExtra(AlarmRingingService.EXTRA_FROM_ALARM_NOTIFICATION, false) == true) {
                notifyRing(
                    alarmId = intent.getStringExtra(AlarmScheduler.EXTRA_ALARM_ID) ?: "",
                    label = intent.getStringExtra(AlarmScheduler.EXTRA_LABEL) ?: "Alarm",
                    timeLabel = intent.getStringExtra(AlarmScheduler.EXTRA_TIME_LABEL) ?: "00:00",
                    soundId = intent.getStringExtra(AlarmScheduler.EXTRA_SOUND_ID) ?: "default",
                    volumeRampMinutes = intent.getIntExtra(AlarmScheduler.EXTRA_VOLUME_RAMP, 0),
                    dismissal = intent.getStringExtra(AlarmScheduler.EXTRA_DISMISSAL) ?: "tap"
                )
            }
        }

        fun notifyRing(
            alarmId: String,
            label: String,
            timeLabel: String,
            soundId: String,
            volumeRampMinutes: Int,
            dismissal: String
        ) {
            val payload = mapOf<String, Any?>(
                "alarmId" to alarmId,
                "label" to label,
                "timeLabel" to timeLabel,
                "soundId" to soundId,
                "volumeRampMinutes" to volumeRampMinutes,
                "dismissal" to dismissal
            )
            val bridgeChannel = activeBridge?.channel
            if (bridgeChannel != null) {
                bridgeChannel.invokeMethod("onAlarmRing", payload)
            } else {
                pendingRingPayload = payload
            }
        }

        fun clearPendingRing() {
            pendingRingPayload = null
        }
    }
}
