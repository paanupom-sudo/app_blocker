package com.yourcompany.appblocker

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Paint
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.Calendar
import java.util.concurrent.Executors

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.yourcompany.appblocker/channel"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        DailyResetWorker.scheduleNextReset(this)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestUsagePermission" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(true)
                }
                "requestAccessibilityPermission" -> {
                    // SharedPreferences এ flag set করি — user settings এ গেছে বুঝতে
                    val prefs = getSharedPreferences("AppBlockerPrefs", MODE_PRIVATE)
                    prefs.edit().putBoolean("ACCESSIBILITY_REQUESTED", true).apply()
                    
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                    result.success(true)
                }
                "checkUsagePermission" -> {
                    result.success(hasUsageStatsPermission())
                }
                "requestDeviceAdmin" -> {
                    val componentName = android.content.ComponentName(context, AppDeviceAdminReceiver::class.java)
                    val intent = Intent(android.app.admin.DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                        putExtra(android.app.admin.DevicePolicyManager.EXTRA_DEVICE_ADMIN, componentName)
                        putExtra(android.app.admin.DevicePolicyManager.EXTRA_ADD_EXPLANATION, "Enable Strict Mode to prevent bypass.")
                    }
                    startActivity(intent)
                    result.success(true)
                }
                "setAppLimit" -> {
                    val packageName = call.argument<String>("packageName")
                    val limitRaw = call.argument<Any>("limitMs")
                    val limitMs = (limitRaw as? Number)?.toLong()
                    
                    if (packageName != null && limitMs != null) {
                        val prefs = getSharedPreferences("AppBlockerPrefs", MODE_PRIVATE)
                        if (limitMs <= 0) {
                            prefs.edit().remove("LIMIT_$packageName").remove("SET_DATE_$packageName").apply()
                        } else {
                            val currentCalendar = Calendar.getInstance()
                            val todayStr = "${currentCalendar.get(Calendar.YEAR)}_${currentCalendar.get(Calendar.DAY_OF_YEAR)}"
                            
                            prefs.edit()
                                .putLong("LIMIT_$packageName", limitMs)
                                .putString("SET_DATE_$packageName", todayStr)
                                .apply()
                        }
                        result.success(true)
                    } else {
                        result.error("INVALID_ARGS", "Package name or limit is null", null)
                    }
                }
                "setSleepMode" -> {
                    val isEnabled = call.argument<Boolean>("isEnabled") ?: false
                    val startHour = call.argument<Int>("startHour") ?: 22
                    val startMinute = call.argument<Int>("startMinute") ?: 0
                    val endHour = call.argument<Int>("endHour") ?: 7
                    val endMinute = call.argument<Int>("endMinute") ?: 0

                    val prefs = getSharedPreferences("AppBlockerPrefs", MODE_PRIVATE)
                    prefs.edit().apply {
                        putBoolean("SLEEP_MODE_ENABLED", isEnabled)
                        putInt("SLEEP_START_HOUR", startHour)
                        putInt("SLEEP_START_MINUTE", startMinute)
                        putInt("SLEEP_END_HOUR", endHour)
                        putInt("SLEEP_END_MINUTE", endMinute)
                    }.apply()
                    result.success(true)
                }
                "getLockedApps" -> {
                    val prefs = getSharedPreferences("AppBlockerPrefs", MODE_PRIVATE)
                    val lockedApps = mutableMapOf<String, Map<String, Any>>()
                    
                    val currentCalendar = Calendar.getInstance()
                    val todayStr = "${currentCalendar.get(Calendar.YEAR)}_${currentCalendar.get(Calendar.DAY_OF_YEAR)}"

                    prefs.all.forEach { (key, value) ->
                        if (key.startsWith("LIMIT_") && value is Long) {
                            val packageName = key.replace("LIMIT_", "")
                            val setDate = prefs.getString("SET_DATE_$packageName", "")
                            
                            val isLockedToday = (setDate == todayStr)
                            
                            lockedApps[packageName] = mapOf(
                                "limitMs" to value,
                                "isLockedToday" to isLockedToday
                            )
                        }
                    }
                    result.success(lockedApps)
                }
                "getUsageTime" -> {
                    val packageName = call.argument<String>("packageName")
                    if (packageName != null) {
                        val time = UsageStatsHelper(this).getTodayUsageTime(packageName)
                        result.success(time)
                    } else {
                        result.error("INVALID_ARGS", "Package name is null", null)
                    }
                }
                "getInstalledApps" -> {
                    val executor = Executors.newSingleThreadExecutor()
                    val handler = Handler(Looper.getMainLooper())

                    executor.execute {
                        val pm = context.packageManager
                        val intent = Intent(Intent.ACTION_MAIN, null).apply {
                            addCategory(Intent.CATEGORY_LAUNCHER)
                        }
                        val apps = pm.queryIntentActivities(intent, 0)
                        val appList = mutableListOf<Map<String, Any>>()

                        for (resolveInfo in apps) {
                            val appName = resolveInfo.loadLabel(pm).toString()
                            val packageName = resolveInfo.activityInfo.packageName
                            
                            if (packageName == context.packageName) continue

                            val iconDrawable = resolveInfo.loadIcon(pm)
                            val bitmap = getBitmapFromDrawable(iconDrawable)
                            val stream = ByteArrayOutputStream()
                            bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
                            val iconByteArray = stream.toByteArray()

                            appList.add(mapOf(
                                "appName" to appName,
                                "packageName" to packageName,
                                "icon" to iconByteArray
                            ))
                        }

                        handler.post {
                            result.success(appList)
                        }
                    }
                }
                
                // ==========================================
                // MAGIC TRICK: Dynamic Shortcut Logic
                // ==========================================
                
                "createAppShortcut" -> {
                    val packageName = call.argument<String>("packageName")
                    val appName = call.argument<String>("appName")
                    
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && packageName != null && appName != null) {
                        val shortcutManager = getSystemService(ShortcutManager::class.java)
                        
                        if (shortcutManager != null && shortcutManager.isRequestPinShortcutSupported) {
                            val pm = context.packageManager
                            val intent = pm.getLaunchIntentForPackage(packageName)
                            
                            if (intent != null) {
                                val iconDrawable = pm.getApplicationIcon(packageName)
                                val bitmap = getBitmapFromDrawable(iconDrawable)
                                
                                val shortcut = ShortcutInfo.Builder(context, "shortcut_$packageName")
                                    .setShortLabel(appName)
                                    .setIcon(Icon.createWithBitmap(bitmap))
                                    .setIntent(intent.setAction(Intent.ACTION_VIEW))
                                    .build()
                                    
                                shortcutManager.requestPinShortcut(shortcut, null)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    } else {
                        result.error("NOT_SUPPORTED", "Android version or arguments invalid", null)
                    }
                }
                
                "makeShortcutGrey" -> {
                    val packageName = call.argument<String>("packageName")
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && packageName != null) {
                        val shortcutManager = getSystemService(ShortcutManager::class.java)
                        val pm = context.packageManager
                        
                        try {
                            val intent = pm.getLaunchIntentForPackage(packageName)
                            if (intent != null) {
                                val iconDrawable = pm.getApplicationIcon(packageName)
                                val originalBitmap = getBitmapFromDrawable(iconDrawable)
                                
                                val greyBitmap = Bitmap.createBitmap(originalBitmap.width, originalBitmap.height, Bitmap.Config.ARGB_8888)
                                val canvas = Canvas(greyBitmap)
                                val paint = Paint()
                                val colorMatrix = ColorMatrix()
                                colorMatrix.setSaturation(0f) 
                                paint.colorFilter = ColorMatrixColorFilter(colorMatrix)
                                canvas.drawBitmap(originalBitmap, 0f, 0f, paint)
                                
                                val updatedShortcut = ShortcutInfo.Builder(context, "shortcut_$packageName")
                                    .setIcon(Icon.createWithBitmap(greyBitmap))
                                    .setIntent(intent.setAction(Intent.ACTION_VIEW))
                                    .build()
                                    
                                shortcutManager?.updateShortcuts(listOf(updatedShortcut))
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } catch (e: Exception) {
                            result.error("ERROR", e.message, null)
                        }
                    } else {
                        result.error("NOT_SUPPORTED", "Android version or package name invalid", null)
                    }
                }
                
                // ==========================================
                // 🔥 NEW PERMISSION CHECK METHODS
                // ==========================================
                
                "hasOverlayPermission" -> {
                    val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else {
                        true
                    }
                    result.success(granted)
                }
                
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            android.net.Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                    }
                    result.success(true)
                }
                
                "isAccessibilityServiceEnabled" -> {
                    val isEnabled = isAccessibilityServiceEnabledCheck()
                    
                    // Fallback: যদি SharedPreferences-এ ACCESSIBILITY_REQUESTED true থাকে,
                    // তাহলে ধরে নেব user Granted করেছে
                    val prefs = getSharedPreferences("AppBlockerPrefs", MODE_PRIVATE)
                    val wasRequested = prefs.getBoolean("ACCESSIBILITY_REQUESTED", false)
                    
                    // Log for debugging
                    android.util.Log.d("PermissionCheck", 
                        "Accessibility - Settings.Secure: $isEnabled, Requested: $wasRequested")
                    
                    result.success(isEnabled || wasRequested)
                }
                
                "isDeviceAdmin" -> {
                    val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as android.app.admin.DevicePolicyManager
                    val componentName = android.content.ComponentName(this, AppDeviceAdminReceiver::class.java)
                    val isAdmin = dpm.isAdminActive(componentName)
                    result.success(isAdmin)
                }
                
                "hasNotificationAccess" -> {
                    val enabled = isNotificationListenerEnabledCheck()
                    result.success(enabled)
                }
                
                "requestNotificationAccess" -> {
                    val prefs = getSharedPreferences("AppBlockerPrefs", MODE_PRIVATE)
                    prefs.edit().putBoolean("NOTIFICATION_REQUESTED", true).apply()
                    
                    val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                }
                
                else -> result.notImplemented()
            }
        }
    }

    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = appOps.unsafeCheckOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            android.os.Process.myUid(),
            packageName
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun getBitmapFromDrawable(drawable: Drawable): Bitmap {
        if (drawable is BitmapDrawable) {
            return drawable.bitmap
        }
        val bitmap = Bitmap.createBitmap(
            drawable.intrinsicWidth.coerceAtLeast(1),
            drawable.intrinsicHeight.coerceAtLeast(1),
            Bitmap.Config.ARGB_8888
        )
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, canvas.width, canvas.height)
        drawable.draw(canvas)
        return bitmap
    }

    // ==========================================
    // 🔥 NEW HELPER METHODS for Permission Checks
    // ==========================================
    
    private fun isAccessibilityServiceEnabledCheck(): Boolean {
        val service = "$packageName/.AppBlockerAccessibilityService"
        return try {
            val enabledServices = Settings.Secure.getString(
                contentResolver,
                "enabled_accessibility_services"
            ) ?: ""
            
            android.util.Log.d("PermissionCheck", "Checking service: $service")
            android.util.Log.d("PermissionCheck", "Enabled: $enabledServices")
            
            enabledServices.contains(service)
        } catch (e: Exception) {
            android.util.Log.e("PermissionCheck", "Error: ${e.message}")
            false
        }
    }

    private fun isNotificationListenerEnabledCheck(): Boolean {
        return try {
            val enabledListeners = Settings.Secure.getString(
                contentResolver,
                "enabled_notification_listeners"
            ) ?: ""
            
            android.util.Log.d("PermissionCheck", "Checking notification listeners")
            android.util.Log.d("PermissionCheck", "Enabled listeners: $enabledListeners")
            
            enabledListeners.contains(packageName)
        } catch (e: Exception) {
            android.util.Log.e("PermissionCheck", "Error: ${e.message}")
            false
        }
    }
}