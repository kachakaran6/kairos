package com.samyukt.kairos.focus

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.text.TextUtils
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class FocusBridge(
    private val context: Context,
    messenger: BinaryMessenger
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "app.kairos/focus"
    }

    private val channel = MethodChannel(messenger, CHANNEL)

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPermissionsStatus" -> {
                result.success(
                    mapOf(
                        "dnd" to isDndGranted(),
                        "accessibility" to isAccessibilityEnabled(),
                        "notificationListener" to isNotificationListenerEnabled()
                    )
                )
            }
            "openDndSettings" -> {
                val intent = Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
                result.success(null)
            }
            "openAccessibilitySettings" -> {
                val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
                result.success(null)
            }
            "openNotificationListenerSettings" -> {
                val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                context.startActivity(intent)
                result.success(null)
            }
            "updateFocusConfig" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                applyConfig(args)
                result.success(true)
            }
            "startFocusLock" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                applyConfig(args)
                FocusLockPrefs.setTempUnlockUntil(context, 0L)
                FocusLockPrefs.setActive(context, true)
                applyDndPolicy(FocusLockPrefs.getMode(context))
                result.success(true)
            }
            "stopFocusLock" -> {
                FocusLockPrefs.setActive(context, false)
                FocusLockPrefs.setTempUnlockUntil(context, 0L)
                clearDndPolicy()
                result.success(true)
            }
            "getInstalledApps" -> {
                result.success(queryLaunchableApps())
            }
            else -> result.notImplemented()
        }
    }

    private fun applyConfig(args: Map<*, *>) {
        (args["mode"] as? String)?.let { FocusLockPrefs.setMode(context, it) }
        (args["blockedPackages"] as? List<*>)?.let { list ->
            FocusLockPrefs.setBlockedPackages(
                context,
                list.filterIsInstance<String>().toSet()
            )
        }
        (args["vipWhatsAppContacts"] as? List<*>)?.let { list ->
            FocusLockPrefs.setVipWhatsAppContacts(
                context,
                list.filterIsInstance<String>().toSet()
            )
        }
        (args["whatsappVipOnly"] as? Boolean)?.let {
            FocusLockPrefs.setWhatsAppVipOnly(context, it)
        }
        (args["challengeType"] as? String)?.let {
            FocusLockPrefs.setChallengeType(context, it)
        }
        val schedEnabled = args["scheduleEnabled"] as? Boolean ?: false
        val startMin = (args["scheduleStartMin"] as? Number)?.toInt() ?: (9 * 60)
        val endMin = (args["scheduleEndMin"] as? Number)?.toInt() ?: (18 * 60)
        FocusLockPrefs.setSchedule(context, schedEnabled, startMin, endMin)
    }

    private fun isDndGranted(): Boolean {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.isNotificationPolicyAccessGranted
    }

    private fun isAccessibilityEnabled(): Boolean {
        val expected = ComponentName(context, KairosAppBlockerService::class.java).flattenToString()
        val enabled = Settings.Secure.getString(
            context.contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabled)
        while (splitter.hasNext()) {
            if (splitter.next().equals(expected, ignoreCase = true)) return true
        }
        return false
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val expected = ComponentName(context, KairosNotificationListener::class.java).flattenToString()
        val flat = Settings.Secure.getString(
            context.contentResolver,
            "enabled_notification_listeners"
        ) ?: return false
        return flat.split(':').any { it.equals(expected, ignoreCase = true) }
    }

    private fun applyDndPolicy(mode: String) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.isNotificationPolicyAccessGranted) return

        if (mode == "total_silence") {
            nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
            return
        }

        val categories = when (mode) {
            "calls_only" -> NotificationManager.Policy.PRIORITY_CATEGORY_CALLS or
                NotificationManager.Policy.PRIORITY_CATEGORY_REPEAT_CALLERS
            "messages_only" -> NotificationManager.Policy.PRIORITY_CATEGORY_MESSAGES
            "calls_and_messages" -> NotificationManager.Policy.PRIORITY_CATEGORY_CALLS or
                NotificationManager.Policy.PRIORITY_CATEGORY_MESSAGES or
                NotificationManager.Policy.PRIORITY_CATEGORY_REPEAT_CALLERS
            else -> NotificationManager.Policy.PRIORITY_CATEGORY_CALLS
        }

        val policy = NotificationManager.Policy(
            categories,
            NotificationManager.Policy.PRIORITY_SENDERS_ANY,
            NotificationManager.Policy.PRIORITY_SENDERS_ANY
        )
        nm.notificationPolicy = policy
        nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
    }

    private fun clearDndPolicy() {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.isNotificationPolicyAccessGranted) return
        nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
    }

    private fun queryLaunchableApps(): List<Map<String, String>> {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, 0)
        }
        return resolveInfos
            .mapNotNull { info ->
                val pkg = info.activityInfo?.packageName ?: return@mapNotNull null
                if (pkg == context.packageName) return@mapNotNull null
                val label = info.loadLabel(pm).toString()
                mapOf("packageName" to pkg, "label" to label)
            }
            .distinctBy { it["packageName"] }
            .sortedBy { it["label"]?.lowercase() }
    }
}
