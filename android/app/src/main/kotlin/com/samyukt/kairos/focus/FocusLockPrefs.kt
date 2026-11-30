package com.samyukt.kairos.focus

import android.content.Context
import android.content.SharedPreferences
import java.util.Calendar

object FocusLockPrefs {
    private const val PREFS_NAME = "kairos_focus_lock"
    private const val KEY_ACTIVE = "active"
    private const val KEY_MODE = "mode" // calls_only, messages_only, calls_and_messages, total_silence
    private const val KEY_BLOCKED_PACKAGES = "blocked_packages"
    private const val KEY_VIP_WHATSAPP = "vip_whatsapp_contacts"
    private const val KEY_WHATSAPP_VIP_ONLY = "whatsapp_vip_only"
    private const val KEY_CHALLENGE_TYPE = "challenge_type" // math, typing, hold3
    private const val KEY_SCHEDULE_ENABLED = "schedule_enabled"
    private const val KEY_SCHEDULE_START_MIN = "schedule_start_min"
    private const val KEY_SCHEDULE_END_MIN = "schedule_end_min"
    private const val KEY_TEMP_UNLOCK_UNTIL_MS = "temp_unlock_until_ms"

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun isActive(context: Context): Boolean = prefs(context).getBoolean(KEY_ACTIVE, false)

    fun setActive(context: Context, active: Boolean) {
        prefs(context).edit().putBoolean(KEY_ACTIVE, active).apply()
    }

    fun getMode(context: Context): String =
        prefs(context).getString(KEY_MODE, "calls_only") ?: "calls_only"

    fun setMode(context: Context, mode: String) {
        prefs(context).edit().putString(KEY_MODE, mode).apply()
    }

    fun getBlockedPackages(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_BLOCKED_PACKAGES, emptySet()) ?: emptySet()

    fun setBlockedPackages(context: Context, packages: Set<String>) {
        prefs(context).edit().putStringSet(KEY_BLOCKED_PACKAGES, packages).apply()
    }

    fun getVipWhatsAppContacts(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_VIP_WHATSAPP, emptySet()) ?: emptySet()

    fun setVipWhatsAppContacts(context: Context, contacts: Set<String>) {
        prefs(context).edit().putStringSet(KEY_VIP_WHATSAPP, contacts).apply()
    }

    fun isWhatsAppVipOnly(context: Context): Boolean =
        prefs(context).getBoolean(KEY_WHATSAPP_VIP_ONLY, false)

    fun setWhatsAppVipOnly(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_WHATSAPP_VIP_ONLY, enabled).apply()
    }

    fun getChallengeType(context: Context): String =
        prefs(context).getString(KEY_CHALLENGE_TYPE, "math") ?: "math"

    fun setChallengeType(context: Context, type: String) {
        prefs(context).edit().putString(KEY_CHALLENGE_TYPE, type).apply()
    }

    fun setSchedule(context: Context, enabled: Boolean, startMin: Int, endMin: Int) {
        prefs(context).edit()
            .putBoolean(KEY_SCHEDULE_ENABLED, enabled)
            .putInt(KEY_SCHEDULE_START_MIN, startMin)
            .putInt(KEY_SCHEDULE_END_MIN, endMin)
            .apply()
    }

    fun isScheduleEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_SCHEDULE_ENABLED, false)

    fun setTempUnlockUntil(context: Context, untilMs: Long) {
        prefs(context).edit().putLong(KEY_TEMP_UNLOCK_UNTIL_MS, untilMs).apply()
    }

    fun isTempUnlocked(context: Context): Boolean {
        val until = prefs(context).getLong(KEY_TEMP_UNLOCK_UNTIL_MS, 0L)
        return System.currentTimeMillis() < until
    }

    /** Returns true if Focus Lock is currently enforcing (manual active OR inside scheduled window) and not temp-unlocked. */
    fun isEnforcingNow(context: Context): Boolean {
        if (isTempUnlocked(context)) return false
        if (isActive(context)) return true
        val p = prefs(context)
        if (!p.getBoolean(KEY_SCHEDULE_ENABLED, false)) return false
        val start = p.getInt(KEY_SCHEDULE_START_MIN, 9 * 60)
        val end = p.getInt(KEY_SCHEDULE_END_MIN, 18 * 60)
        val cal = Calendar.getInstance()
        val nowMin = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        return if (start <= end) {
            nowMin in start until end
        } else {
            nowMin >= start || nowMin < end
        }
    }
}
