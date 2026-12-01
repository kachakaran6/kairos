package com.samyukt.kairos.focus

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class KairosNotificationListener : NotificationListenerService() {

    companion object {
        private val WHATSAPP_PACKAGES = setOf(
            "com.whatsapp",
            "com.whatsapp.w4b"
        )
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        if (!FocusLockPrefs.isEnforcingNow(this)) return
        if (!FocusLockPrefs.isWhatsAppVipOnly(this)) return

        val pkg = sbn.packageName ?: return
        if (!WHATSAPP_PACKAGES.contains(pkg)) return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        if (title.isEmpty()) return

        // When WhatsApp App Lock / Chat Lock is enabled, WhatsApp hides the sender
        // and posts a generic title ("WhatsApp", "WhatsApp Business", "Locked chat").
        // Allow those through so VIP messages aren't silently lost.
        val lowerTitle = title.lowercase()
        if (lowerTitle == "whatsapp" ||
            lowerTitle == "whatsapp business" ||
            lowerTitle.contains("locked chat")
        ) {
            return
        }

        val vips = FocusLockPrefs.getVipWhatsAppContacts(this)
        val isVip = vips.any { vip ->
            vip.isNotBlank() && title.contains(vip.trim(), ignoreCase = true)
        }

        if (!isVip) {
            cancelNotification(sbn.key)
        }
    }
}
