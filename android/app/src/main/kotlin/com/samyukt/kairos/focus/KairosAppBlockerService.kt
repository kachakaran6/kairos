package com.samyukt.kairos.focus

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.view.accessibility.AccessibilityEvent

class KairosAppBlockerService : AccessibilityService() {

    private var lastBlockedLaunchMs: Long = 0L

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return

        val pkg = event.packageName?.toString() ?: return
        if (pkg == packageName) return // never block Kairos itself

        if (!FocusLockPrefs.isEnforcingNow(this)) return

        val blocked = FocusLockPrefs.getBlockedPackages(this)
        if (!blocked.contains(pkg)) return

        val now = System.currentTimeMillis()
        if (now - lastBlockedLaunchMs < 800L) return
        lastBlockedLaunchMs = now

        val intent = Intent(this, FocusLockOverlayActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            putExtra(FocusLockOverlayActivity.EXTRA_BLOCKED_PACKAGE, pkg)
        }
        startActivity(intent)
    }

    override fun onInterrupt() {
        // No-op
    }
}
