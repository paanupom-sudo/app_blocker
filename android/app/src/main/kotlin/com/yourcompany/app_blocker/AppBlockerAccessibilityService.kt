package com.yourcompany.appblocker

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Paint
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Toast

class AppBlockerAccessibilityService : AccessibilityService() {

    private lateinit var usageStatsHelper: UsageStatsHelper
    private lateinit var prefs: SharedPreferences
    
    private val handler = Handler(Looper.getMainLooper())
    
    private var currentForegroundPackage: String? = null
    private var sessionStartTime: Long = 0L
    private var initialUsageTime: Long = 0L

    private val periodicCheckRunnable = object : Runnable {
        override fun run() {
            currentForegroundPackage?.let { packageName ->
                
                // ১. আগে স্লিপ মোড চেক করবে
                if (isSleepModeActive() && packageName != "com.android.deskclock" && packageName != "com.android.dialer") {
                    blockApp(packageName, "SLEEP_MODE")
                    return
                }

                // ২. এরপর ডেইলি লিমিট চেক করবে (লাইভ ট্র্যাকিং)
                val dailyLimitMs = prefs.getLong("LIMIT_$packageName", -1L)
                if (dailyLimitMs != -1L) {
                    val currentSessionTime = System.currentTimeMillis() - sessionStartTime
                    val totalUsageMs = initialUsageTime + currentSessionTime
                    
                    if (totalUsageMs >= dailyLimitMs) {
                        blockApp(packageName, "TIME_LIMIT")
                        return
                    }
                }
                
                // টাইম শেষ না হলে ৫ সেকেন্ড পর আবার চেক করবে
                handler.postDelayed(this, 5000)
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        usageStatsHelper = UsageStatsHelper(this)
        prefs = getSharedPreferences("AppBlockerPrefs", MODE_PRIVATE)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        val packageName = event.packageName?.toString() ?: return

        // --- স্মার্ট আনইনস্টল প্রিভেনশন (Strict Mode) ---
        if (packageName == "com.android.settings" || packageName == "com.google.android.packageinstaller") {
            val rootNode = rootInActiveWindow
            val hasDangerKeywords = isNodeContainingText(rootNode, "uninstall") ||
                                    isNodeContainingText(rootNode, "force stop") ||
                                    isNodeContainingText(rootNode, "deactivate") ||
                                    isNodeContainingText(rootNode, "আনইনস্টল")

            if (hasDangerKeywords && (isNodeContainingText(rootNode, "App Blocker") || isNodeContainingText(rootNode, "Digital Wellbeing"))) {
                performGlobalAction(GLOBAL_ACTION_HOME)
                Handler(Looper.getMainLooper()).post {
                    Toast.makeText(applicationContext, "STRICT MODE: Nice try, but you can't bypass this!", Toast.LENGTH_LONG).show()
                }
                return
            }
        }

        if (packageName == "com.android.systemui" || packageName == applicationContext.packageName) return

        // --- লাইভ সেশন স্টার্টার ---
        if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            if (currentForegroundPackage != packageName) {
                currentForegroundPackage = packageName
                sessionStartTime = System.currentTimeMillis()
                initialUsageTime = usageStatsHelper.getTodayUsageTime(packageName)
                
                handler.removeCallbacks(periodicCheckRunnable)
                handler.post(periodicCheckRunnable)
            }
        }
    }

    private fun isSleepModeActive(): Boolean {
        if (!prefs.getBoolean("SLEEP_MODE_ENABLED", false)) return false

        val startHour = prefs.getInt("SLEEP_START_HOUR", 22)
        val startMin = prefs.getInt("SLEEP_START_MINUTE", 0)
        val endHour = prefs.getInt("SLEEP_END_HOUR", 7)
        val endMin = prefs.getInt("SLEEP_END_MINUTE", 0)

        val cal = java.util.Calendar.getInstance()
        val currentHour = cal.get(java.util.Calendar.HOUR_OF_DAY)
        val currentMin = cal.get(java.util.Calendar.MINUTE)

        val currentTime = currentHour * 60 + currentMin
        val startTime = startHour * 60 + startMin
        val endTime = endHour * 60 + endMin

        return if (startTime < endTime) {
            currentTime in startTime..endTime
        } else {
            currentTime >= startTime || currentTime <= endTime
        }
    }

    private fun isNodeContainingText(node: AccessibilityNodeInfo?, text: String): Boolean {
        if (node == null) return false
        
        val nodeText = node.text?.toString()?.lowercase()
        val nodeDesc = node.contentDescription?.toString()?.lowercase()
        val searchText = text.lowercase()

        if (nodeText != null && nodeText.contains(searchText)) return true
        if (nodeDesc != null && nodeDesc.contains(searchText)) return true

        for (i in 0 until node.childCount) {
            if (isNodeContainingText(node.getChild(i), text)) return true
        }
        return false
    }

    private fun blockApp(packageName: String, reason: String) {
        currentForegroundPackage = null
        handler.removeCallbacks(periodicCheckRunnable)

        // ── Phase 1: Launch BlockActivity IMMEDIATELY as a full-screen takeover ──
        //    Do this first so it's already queued before we start spamming global actions.
        val blockIntent = Intent(this, BlockActivity::class.java).apply {
            putExtra("BLOCKED_PACKAGE", packageName)
            putExtra("BLOCK_REASON", reason)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TASK or
                Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS or
                Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY
            )
        }

        // Start BlockActivity without any delay so it enters the pending state immediately
        startActivity(blockIntent)

        // ── Phase 2: Tiny delay, then hammer global actions ──
        //    The 50ms gives the system a frame to register the new Intent before we
        //    start destroying the current window's state.
        handler.postDelayed({

            // Press BACK repeatedly to kill any dialog, overlay, or system panel
            // that might be on top (PIN prompt, permission dialog, split-screen, etc.)
            repeat(3) {
                performGlobalAction(GLOBAL_ACTION_BACK)
                // Brief yield so each BACK registers as a separate event
                try { Thread.sleep(25) } catch (_: InterruptedException) {}
            }

            // ── Phase 3: HOME to force the blocked app out of focus ──
            performGlobalAction(GLOBAL_ACTION_HOME)

            // ── Phase 4: Re-launch BlockActivity after HOME ──
            //    Some launchers or system UIs steal focus after HOME, so we re-assert
            //    BlockActivity on top with a second staggered launch.
            handler.postDelayed({
                startActivity(blockIntent)

                // ── Phase 5: Final BACK barrage in case the re-launch was interrupted ──
                handler.postDelayed({
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    performGlobalAction(GLOBAL_ACTION_BACK)

                    // ── Phase 6: One more HOME + BlockActivity re-launch for good measure ──
                    handler.postDelayed({
                        performGlobalAction(GLOBAL_ACTION_HOME)
                        handler.postDelayed({
                            startActivity(blockIntent)
                        }, 40)
                    }, 40)
                }, 60)
            }, 60)

        }, 50)  // ← Tiny 50ms delay before first global action

        // ── Grey-shortcut logic (unchanged, runs in parallel) ──
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                val shortcutManager = getSystemService(ShortcutManager::class.java)
                val pm = packageManager
                val iconDrawable = pm.getApplicationIcon(packageName)

                var originalBitmap: Bitmap? = null
                if (iconDrawable is BitmapDrawable) {
                    originalBitmap = iconDrawable.bitmap
                } else {
                    originalBitmap = Bitmap.createBitmap(
                        iconDrawable.intrinsicWidth.coerceAtLeast(1),
                        iconDrawable.intrinsicHeight.coerceAtLeast(1),
                        Bitmap.Config.ARGB_8888
                    )
                    val canvas = Canvas(originalBitmap)
                    iconDrawable.setBounds(0, 0, canvas.width, canvas.height)
                    iconDrawable.draw(canvas)
                }

                if (originalBitmap != null) {
                    val greyBitmap = Bitmap.createBitmap(
                        originalBitmap.width, originalBitmap.height, Bitmap.Config.ARGB_8888
                    )
                    val canvas = Canvas(greyBitmap)
                    val paint = Paint()
                    val colorMatrix = ColorMatrix()
                    colorMatrix.setSaturation(0f)
                    paint.colorFilter = ColorMatrixColorFilter(colorMatrix)
                    canvas.drawBitmap(originalBitmap, 0f, 0f, paint)

                    val intent = pm.getLaunchIntentForPackage(packageName)
                    if (intent != null) {
                        val updatedShortcut = ShortcutInfo.Builder(this, "shortcut_$packageName")
                            .setIcon(Icon.createWithBitmap(greyBitmap))
                            .setIntent(intent.setAction(Intent.ACTION_VIEW))
                            .build()
                        shortcutManager?.updateShortcuts(listOf(updatedShortcut))
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
    }

    override fun onInterrupt() {
        handler.removeCallbacks(periodicCheckRunnable)
    }

    override fun onDestroy() {
        super.onDestroy()
        handler.removeCallbacks(periodicCheckRunnable)
    }
}