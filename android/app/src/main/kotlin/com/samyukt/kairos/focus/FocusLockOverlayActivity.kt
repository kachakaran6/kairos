package com.samyukt.kairos.focus

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.random.Random

class FocusLockOverlayActivity : Activity() {

    companion object {
        const val EXTRA_BLOCKED_PACKAGE = "blocked_package"
        private const val COMMITMENT_PHRASE = "i choose deep work over distraction right now"
    }

    private var challengeStep = 0
    private var mathAnswer = 0
    private var holdCount = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val blockedPkg = intent.getStringExtra(EXTRA_BLOCKED_PACKAGE) ?: "this app"
        val appLabel = try {
            val pm = packageManager
            pm.getApplicationLabel(pm.getApplicationInfo(blockedPkg, 0)).toString()
        } catch (_: Exception) {
            blockedPkg
        }

        val challengeType = FocusLockPrefs.getChallengeType(this)

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#0D0D12"))
            setPadding(64, 96, 64, 96)
        }

        val badge = TextView(this).apply {
            text = "KAIROS FOCUS LOCK"
            textSize = 12f
            setTextColor(Color.parseColor("#8B7CF6"))
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }

        val title = TextView(this).apply {
            text = "$appLabel is locked"
            textSize = 28f
            setTextColor(Color.WHITE)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, 24, 0, 12)
        }

        val subtitle = TextView(this).apply {
            text = "Focus mode is active. Stay on track — or complete the friction challenge below to unlock for 5 minutes."
            textSize = 15f
            setTextColor(Color.parseColor("#A0A0B0"))
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 48)
        }

        val backBtn = Button(this).apply {
            text = "Back to Work"
            textSize = 16f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#6D5CE7"))
            setPadding(48, 32, 48, 32)
            setOnClickListener { goHome() }
        }

        val challengeContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            visibility = View.GONE
            setPadding(0, 32, 0, 0)
        }

        val challengePrompt = TextView(this).apply {
            textSize = 16f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, 16)
        }

        val challengeInput = EditText(this).apply {
            setTextColor(Color.WHITE)
            setHintTextColor(Color.parseColor("#666677"))
            setBackgroundColor(Color.parseColor("#1A1A24"))
            setPadding(32, 24, 32, 24)
            gravity = Gravity.CENTER
        }

        val challengeError = TextView(this).apply {
            textSize = 13f
            setTextColor(Color.parseColor("#FF6B6B"))
            gravity = Gravity.CENTER
            setPadding(0, 12, 0, 12)
        }

        val submitBtn = Button(this).apply {
            text = "Verify"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#2A2A38"))
        }

        fun setupMathStep() {
            val a = Random.nextInt(12, 49)
            val b = Random.nextInt(3, 9)
            val c = Random.nextInt(11, 35)
            mathAnswer = a * b + c
            challengePrompt.text = "Step ${challengeStep + 1}/2: Solve $a × $b + $c = ?"
            challengeInput.setText("")
            challengeInput.hint = "Enter answer"
            challengeInput.visibility = View.VISIBLE
            challengeError.text = ""
        }

        fun setupChallenge() {
            challengeContainer.visibility = View.VISIBLE
            when (challengeType) {
                "typing" -> {
                    challengePrompt.text = "Type exactly:\n\"$COMMITMENT_PHRASE\""
                    challengeInput.setText("")
                    challengeInput.hint = "Type the phrase..."
                    challengeInput.visibility = View.VISIBLE
                    submitBtn.text = "Unlock 5 min"
                }
                "hold3" -> {
                    holdCount = 0
                    challengeInput.visibility = View.GONE
                    challengePrompt.text = "Deliberate Unlock: Tap 3 times (0/3)"
                    submitBtn.text = "Confirm Step 1/3"
                }
                else -> {
                    challengeStep = 0
                    setupMathStep()
                    submitBtn.text = "Check Answer"
                }
            }
        }

        submitBtn.setOnClickListener {
            when (challengeType) {
                "typing" -> {
                    if (challengeInput.text.toString().trim().equals(COMMITMENT_PHRASE, ignoreCase = true)) {
                        grantTempUnlock()
                    } else {
                        challengeError.text = "Phrase does not match. Stay focused or type it accurately."
                    }
                }
                "hold3" -> {
                    holdCount++
                    if (holdCount >= 3) {
                        grantTempUnlock()
                    } else {
                        challengePrompt.text = "Deliberate Unlock: Tap 3 times ($holdCount/3)"
                        submitBtn.text = "Confirm Step ${holdCount + 1}/3"
                    }
                }
                else -> {
                    val entered = challengeInput.text.toString().trim().toIntOrNull()
                    if (entered == mathAnswer) {
                        challengeStep++
                        if (challengeStep >= 2) {
                            grantTempUnlock()
                        } else {
                            setupMathStep()
                        }
                    } else {
                        challengeError.text = "Incorrect. Try again."
                    }
                }
            }
        }

        val unlockTrigger = Button(this).apply {
            text = "Need 5 min? Start Friction Challenge"
            textSize = 13f
            setTextColor(Color.parseColor("#888899"))
            setBackgroundColor(Color.TRANSPARENT)
            setPadding(24, 32, 24, 16)
            setOnClickListener {
                visibility = View.GONE
                setupChallenge()
            }
        }

        challengeContainer.addView(challengePrompt)
        challengeContainer.addView(challengeInput)
        challengeContainer.addView(challengeError)
        challengeContainer.addView(submitBtn)

        root.addView(badge)
        root.addView(title)
        root.addView(subtitle)
        root.addView(backBtn)
        root.addView(unlockTrigger)
        root.addView(challengeContainer)

        setContentView(root)
    }

    private fun grantTempUnlock() {
        FocusLockPrefs.setTempUnlockUntil(this, System.currentTimeMillis() + 5 * 60 * 1000L)
        finish()
    }

    private fun goHome() {
        val home = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(home)
        finish()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        goHome()
    }
}
