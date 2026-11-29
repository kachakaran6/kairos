package com.samyukt.kairos.alarms

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import com.samyukt.kairos.MainActivity
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

object AlarmScheduler {
    private const val PREFS_NAME = "kairos_alarms_native"
    private const val KEY_ALARMS_JSON = "alarms_json"
    private const val KEY_SCHEDULED_IDS = "scheduled_ids"
    private const val SNOOZE_REQUEST_CODE = 900900

    fun syncAlarms(context: Context, alarms: List<Map<String, Any?>>) {
        val jsonArray = JSONArray()
        for (alarm in alarms) {
            val obj = JSONObject()
            obj.put("id", alarm["id"]?.toString() ?: continue)
            obj.put("label", alarm["label"]?.toString() ?: "Alarm")
            obj.put("hour", (alarm["hour"] as? Number)?.toInt() ?: 0)
            obj.put("minute", (alarm["minute"] as? Number)?.toInt() ?: 0)
            obj.put("enabled", alarm["enabled"] as? Boolean ?: true)
            obj.put("wakeWindowMinutes", (alarm["wakeWindowMinutes"] as? Number)?.toInt() ?: 0)
            obj.put("volumeRampMinutes", (alarm["volumeRampMinutes"] as? Number)?.toInt() ?: 0)
            obj.put("dismissal", alarm["dismissal"]?.toString() ?: "tap")
            obj.put("skipNext", alarm["skipNext"] as? Boolean ?: false)
            obj.put("soundId", alarm["soundId"]?.toString() ?: "default")
            obj.put("soundName", alarm["soundName"]?.toString() ?: "Default Alarm")
            obj.put("vibrate", alarm["vibrate"] as? Boolean ?: true)
            obj.put("snoozeMinutes", (alarm["snoozeMinutes"] as? Number)?.toInt() ?: 5)
            val snoozedMs = (alarm["snoozedUntilEpochMs"] as? Number)?.toLong()
            if (snoozedMs != null) {
                obj.put("snoozedUntilEpochMs", snoozedMs)
            }
            val repeatDays = JSONArray()
            val days = alarm["repeatDays"] as? List<*> ?: emptyList<Any>()
            for (d in days) {
                if (d is Number) repeatDays.put(d.toInt())
            }
            obj.put("repeatDays", repeatDays)
            jsonArray.put(obj)
        }

        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ALARMS_JSON, jsonArray.toString())
            .apply()

        scheduleAll(context)
    }

    fun scheduleAll(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        // Cancel previously scheduled alarms first.
        val previousIds = prefs.getStringSet(KEY_SCHEDULED_IDS, emptySet()) ?: emptySet()
        for (id in previousIds) {
            cancelPendingIntent(context, alarmManager, id.hashCode())
        }

        val rawJson = prefs.getString(KEY_ALARMS_JSON, null) ?: run {
            prefs.edit().putStringSet(KEY_SCHEDULED_IDS, emptySet()).apply()
            return
        }

        val array = try {
            JSONArray(rawJson)
        } catch (_: Exception) {
            JSONArray()
        }

        val newScheduledIds = mutableSetOf<String>()
        val nowMs = System.currentTimeMillis()

        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            val snoozedMs = obj.optLong("snoozedUntilEpochMs", 0L)
            val isSnoozed = snoozedMs > nowMs
            if (!obj.optBoolean("enabled", true) && !isSnoozed) continue
            val id = obj.optString("id", "")
            if (id.isEmpty()) continue

            val triggerMs = if (isSnoozed) snoozedMs else (computeNextTriggerMs(obj, nowMs) ?: continue)
            scheduleExactAlarm(context, alarmManager, obj, triggerMs, id.hashCode())
            newScheduledIds.add(id)
        }

        prefs.edit().putStringSet(KEY_SCHEDULED_IDS, newScheduledIds).apply()
    }

    fun markOneOffFired(context: Context, alarmId: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val rawJson = prefs.getString(KEY_ALARMS_JSON, null) ?: return
        val array = try {
            JSONArray(rawJson)
        } catch (_: Exception) {
            return
        }
        var changed = false
        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            if (obj.optString("id") == alarmId) {
                val repeats = (obj.optJSONArray("repeatDays")?.length() ?: 0) > 0
                if (!repeats) {
                    obj.put("enabled", false)
                    changed = true
                }
                obj.put("skipNext", false)
            }
        }
        if (changed) {
            prefs.edit().putString(KEY_ALARMS_JSON, array.toString()).apply()
        }
        scheduleAll(context)
    }

    fun scheduleSnooze(
        context: Context,
        label: String,
        soundId: String,
        volumeRampMinutes: Int,
        dismissal: String,
        snoozeMinutes: Int = 5,
        vibrate: Boolean = true
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val triggerMs = System.currentTimeMillis() + snoozeMinutes * 60 * 1000L
        val cal = Calendar.getInstance().apply { timeInMillis = triggerMs }
        val snoozeObj = JSONObject().apply {
            put("id", "snooze_${System.currentTimeMillis()}")
            put("label", if (label.startsWith("Snooze")) label else "Snooze · $label")
            put("hour", cal.get(Calendar.HOUR_OF_DAY))
            put("minute", cal.get(Calendar.MINUTE))
            put("soundId", soundId)
            put("volumeRampMinutes", volumeRampMinutes)
            put("dismissal", dismissal)
            put("vibrate", vibrate)
            put("snoozeMinutes", snoozeMinutes)
            put("repeatDays", JSONArray())
        }
        scheduleExactAlarm(context, alarmManager, snoozeObj, triggerMs, SNOOZE_REQUEST_CODE)
    }

    fun getSoundUri(context: Context, soundId: String?): Uri? {
        if (soundId == "silent") return null
        if (soundId.isNullOrBlank() || soundId == "default") {
            return RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        }
        return try {
            Uri.parse(soundId)
        } catch (_: Exception) {
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        }
    }

    private fun scheduleExactAlarm(
        context: Context,
        alarmManager: AlarmManager,
        obj: JSONObject,
        triggerMs: Long,
        requestCode: Int
    ) {
        val hour = obj.optInt("hour", 0)
        val minute = obj.optInt("minute", 0)
        val timeLabel = "%02d:%02d".format(hour, minute)
        val repeats = (obj.optJSONArray("repeatDays")?.length() ?: 0) > 0

        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_ALARM_TRIGGERED
            putExtra(EXTRA_ALARM_ID, obj.optString("id", ""))
            putExtra(EXTRA_LABEL, obj.optString("label", "Alarm"))
            putExtra(EXTRA_TIME_LABEL, timeLabel)
            putExtra(EXTRA_SOUND_ID, obj.optString("soundId", "default"))
            putExtra(EXTRA_VOLUME_RAMP, obj.optInt("volumeRampMinutes", 0))
            putExtra(EXTRA_DISMISSAL, obj.optString("dismissal", "tap"))
            putExtra(EXTRA_VIBRATE, obj.optBoolean("vibrate", true))
            putExtra(EXTRA_SNOOZE_MINUTES, obj.optInt("snoozeMinutes", 5))
            putExtra(EXTRA_REPEATS, repeats)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val showIntent = PendingIntent.getActivity(
            context,
            requestCode,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            val info = AlarmManager.AlarmClockInfo(triggerMs, showIntent)
            alarmManager.setAlarmClock(info, pendingIntent)
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMs, pendingIntent)
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerMs, pendingIntent)
            }
        }
    }

    private fun cancelPendingIntent(context: Context, alarmManager: AlarmManager, requestCode: Int) {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = AlarmReceiver.ACTION_ALARM_TRIGGERED
        }
        val existing = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (existing != null) {
            alarmManager.cancel(existing)
            existing.cancel()
        }
    }

    private fun computeNextTriggerMs(obj: JSONObject, nowMs: Long): Long? {
        val hour = obj.optInt("hour", 0)
        val minute = obj.optInt("minute", 0)
        val skipNext = obj.optBoolean("skipNext", false)
        val repeatArray = obj.optJSONArray("repeatDays") ?: JSONArray()
        val repeatDays = mutableSetOf<Int>()
        for (i in 0 until repeatArray.length()) {
            repeatDays.add(repeatArray.optInt(i))
        }

        val first = findFirstOccurrenceMs(nowMs, hour, minute, repeatDays) ?: return null
        if (!skipNext) return first
        return findFirstOccurrenceMs(first + 60_000L, hour, minute, repeatDays)
    }

    private fun findFirstOccurrenceMs(
        fromMs: Long,
        hour: Int,
        minute: Int,
        repeatDays: Set<Int>
    ): Long? {
        val base = Calendar.getInstance().apply { timeInMillis = fromMs }
        for (offset in 0..7) {
            val candidate = (base.clone() as Calendar).apply {
                add(Calendar.DAY_OF_YEAR, offset)
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (candidate.timeInMillis <= fromMs) continue
            // Convert Calendar.DAY_OF_WEEK (Sun=1..Sat=7) to ISO-8601 (Mon=1..Sun=7)
            val isoWeekday = when (candidate.get(Calendar.DAY_OF_WEEK)) {
                Calendar.MONDAY -> 1
                Calendar.TUESDAY -> 2
                Calendar.WEDNESDAY -> 3
                Calendar.THURSDAY -> 4
                Calendar.FRIDAY -> 5
                Calendar.SATURDAY -> 6
                Calendar.SUNDAY -> 7
                else -> 1
            }
            if (repeatDays.isEmpty() || repeatDays.contains(isoWeekday)) {
                return candidate.timeInMillis
            }
        }
        return null
    }

    const val EXTRA_ALARM_ID = "alarmId"
    const val EXTRA_LABEL = "label"
    const val EXTRA_TIME_LABEL = "timeLabel"
    const val EXTRA_SOUND_ID = "soundId"
    const val EXTRA_VOLUME_RAMP = "volumeRampMinutes"
    const val EXTRA_DISMISSAL = "dismissal"
    const val EXTRA_VIBRATE = "vibrate"
    const val EXTRA_SNOOZE_MINUTES = "snoozeMinutes"
    const val EXTRA_REPEATS = "repeats"
}
