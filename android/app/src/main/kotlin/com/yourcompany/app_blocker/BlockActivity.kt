package com.yourcompany.appblocker

import android.app.Activity
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView

class BlockActivity : Activity() {

    private val resetReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "com.yourcompany.appblocker.RESET_LOCK") {
                removeSystemOverlay()
                finishAffinity()
            }
        }
    }

    private var systemOverlayView: View? = null
    private var overlayParams: WindowManager.LayoutParams? = null
    private val handler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // ── 1. পূর্ণ স্ক্রিন মোড ও ওয়েক-লক সক্রিয় করা ──
        window.apply {
            addFlags(
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD or
                WindowManager.LayoutParams.FLAG_SECURE or
                WindowManager.LayoutParams.FLAG_FULLSCREEN
            )
        }
        
        // ── 2. সিস্টেম UI সম্পূর্ণ লুকানো ──
        hideSystemUI()

        // ── 3. স্ক্রিন চালু করা এবং লকস্ক্রিন বাইপাস করা ──
        wakeUpAndUnlock()

        // ── 4. ইউজার ইন্টারফেস তৈরি ──
        val packageName = intent.getStringExtra("BLOCKED_PACKAGE") ?: "This App"
        val blockReason = intent.getStringExtra("BLOCK_REASON") ?: "TIME_LIMIT"

        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#FA000000"))
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        }

        val displayMessage = if (blockReason == "SLEEP_MODE") {
            "BEDTIME MODE ACTIVATED 🌙\n\n$packageName is locked.\nPut your phone away and go to sleep!"
        } else {
            "STRICT LOCK ACTIVATED 🛑\n\n$packageName is locked for today.\nFocus on your real life!"
        }

        val textView = TextView(this).apply {
            text = displayMessage
            textSize = 22f
            setTextColor(Color.parseColor(if (blockReason == "SLEEP_MODE") "#00E5FF" else "#FF3333"))
            gravity = Gravity.CENTER
            setPadding(50, 50, 50, 50)
        }

        layout.addView(textView)
        setContentView(layout)

        // ── 5. সিস্টেম-ওভাররাইডিং ওভারলে বসানো (TYPE_SYSTEM_ALERT) ──
        //    Manifest-এ SYSTEM_ALERT_WINDOW পারমিশন আছে, তাই কাজ করবে
        handler.postDelayed({
            showSystemOverlay()
        }, 100)

        // ── 6. ব্রডকাস্ট রিসিভার রেজিস্টার করা ──
        val filter = IntentFilter("com.yourcompany.appblocker.RESET_LOCK")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(resetReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("Unchecked_cast")
            registerReceiver(resetReceiver, filter)
        }

        // ── 7. পিরিয়ডিক রি-চেক: ২ সেকেন্ড পর পর আবার hideSystemUI() কল ──
        handler.post(object : Runnable {
            override fun run() {
                if (!isFinishing && !isDestroyed) {
                    hideSystemUI()
                    handler.postDelayed(this, 2000)
                }
            }
        })
    }

    // ── স্ক্রিন চালু ও আনলক করার মেথড ──
    private fun wakeUpAndUnlock() {
        try {
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                km.requestDismissKeyguard(this, null)
            } else {
                @Suppress("DEPRECATION")
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                @Suppress("DEPRECATION")
                val wl = pm.newWakeLock(
                    PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                    PowerManager.ACQUIRE_CAUSES_WAKEUP,
                    "AppBlocker:WakeLock"
                )
                wl.acquire(3000)
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    // ── সিস্টেম UI সম্পূর্ণ লুকানো ──
    private fun hideSystemUI() {
        window.decorView.systemUiVisibility = (
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
            View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
            View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
            View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
            View.SYSTEM_UI_FLAG_FULLSCREEN or
            View.SYSTEM_UI_FLAG_LOW_PROFILE
        )
        window.decorView.setOnSystemUiVisibilityChangeListener { visibility ->
            if (visibility and View.SYSTEM_UI_FLAG_FULLSCREEN == 0) {
                handler.postDelayed({
                    hideSystemUI()
                }, 100)
            }
        }
        
if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
    }

    // ── SYSTEM_ALERT উইন্ডো ওভারলে (Manifest-এ পারমিশন আছে) ──
    private fun showSystemOverlay() {
        if (systemOverlayView != null) return

        try {
            val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager

            val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_SYSTEM_ALERT
            }

            overlayParams = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                overlayType,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_SECURE or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                x = 0
                y = 0
            }

            systemOverlayView = View(this).apply {
                setBackgroundColor(Color.argb(1, 0, 0, 0))
                setOnTouchListener { _, _ -> true }
            }

            wm.addView(systemOverlayView, overlayParams)
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun removeSystemOverlay() {
        systemOverlayView?.let { view ->
            try {
                val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
                wm.removeView(view)
            } catch (_: Exception) {}
            systemOverlayView = null
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            hideSystemUI()
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_VOLUME_UP || 
            keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
            keyCode == KeyEvent.KEYCODE_VOLUME_MUTE) {
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onBackPressed() {
        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK
        }
        startActivity(homeIntent)

        val restartIntent = Intent(this, BlockActivity::class.java).apply {
            putExtra("BLOCKED_PACKAGE", intent.getStringExtra("BLOCKED_PACKAGE"))
            putExtra("BLOCK_REASON", intent.getStringExtra("BLOCK_REASON"))
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                     Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        startActivity(restartIntent)
        finish()
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            unregisterReceiver(resetReceiver)
        } catch (_: Exception) {}
        removeSystemOverlay()
        handler.removeCallbacksAndMessages(null)
    }
}