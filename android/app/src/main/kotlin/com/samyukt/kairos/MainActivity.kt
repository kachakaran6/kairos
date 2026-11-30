package com.samyukt.kairos

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import com.samyukt.kairos.alarms.AlarmBridge
import com.samyukt.kairos.alarms.AlarmRingingService
import com.samyukt.kairos.ecosystem.PlayEcosystemManager
import com.samyukt.kairos.focus.FocusBridge
import com.samyukt.kairos.timers.TimerBridge
import com.samyukt.kairos.widgets.KairosWidgetTicker
import com.samyukt.kairos.widgets.WidgetOemManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {

    private lateinit var playEcosystemManager: PlayEcosystemManager
    private lateinit var widgetOemManager: WidgetOemManager
    private lateinit var alarmBridge: AlarmBridge
    private lateinit var timerBridge: TimerBridge
    private lateinit var focusBridge: FocusBridge

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyAlarmWindowFlags(intent)
        AlarmBridge.handleIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        applyAlarmWindowFlags(intent)
        AlarmBridge.handleIntent(intent)
    }

    private fun applyAlarmWindowFlags(intent: Intent?) {
        val fromAlarm = intent?.getBooleanExtra(
            AlarmRingingService.EXTRA_FROM_ALARM_NOTIFICATION,
            false
        ) == true
        if (fromAlarm) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                setShowWhenLocked(true)
                setTurnScreenOn(true)
            } else {
                @Suppress("DEPRECATION")
                window.addFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        playEcosystemManager = PlayEcosystemManager(this)
        playEcosystemManager.register(flutterEngine.dartExecutor.binaryMessenger)

        widgetOemManager = WidgetOemManager(this)
        widgetOemManager.register(flutterEngine.dartExecutor.binaryMessenger)

        alarmBridge = AlarmBridge(this)
        alarmBridge.register(flutterEngine.dartExecutor.binaryMessenger)

        timerBridge = TimerBridge(applicationContext)
        timerBridge.register(flutterEngine.dartExecutor.binaryMessenger)

        focusBridge = FocusBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)

        KairosWidgetTicker.start(applicationContext)
    }

    override fun onResume() {
        super.onResume()
        if (::playEcosystemManager.isInitialized) {
            playEcosystemManager.onResume()
        }
        KairosWidgetTicker.start(applicationContext)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (::alarmBridge.isInitialized &&
            alarmBridge.onActivityResult(requestCode, resultCode, data)
        ) {
            return
        }
        if (::playEcosystemManager.isInitialized &&
            playEcosystemManager.onActivityResult(requestCode, resultCode, data)
        ) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        if (::playEcosystemManager.isInitialized) {
            playEcosystemManager.unregister()
        }
        if (::widgetOemManager.isInitialized) {
            widgetOemManager.unregister()
        }
        if (::alarmBridge.isInitialized) {
            alarmBridge.unregister()
        }
        super.onDestroy()
    }
}
