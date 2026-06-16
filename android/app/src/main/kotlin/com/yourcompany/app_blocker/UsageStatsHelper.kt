package com.yourcompany.appblocker

import android.app.usage.UsageStatsManager
import android.content.Context
import java.util.Calendar

class UsageStatsHelper(private val context: Context) {

    fun getTodayUsageTime(packageName: String): Long {
        val usageStatsManager = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        
        val calendar = Calendar.getInstance()
        calendar.set(Calendar.HOUR_OF_DAY, 0)
        calendar.set(Calendar.MINUTE, 0)
        calendar.set(Calendar.SECOND, 0)
        calendar.set(Calendar.MILLISECOND, 0)
        val startTime = calendar.timeInMillis
        val endTime = System.currentTimeMillis()

        val stats = usageStatsManager.queryUsageStats(
            UsageStatsManager.INTERVAL_DAILY,
            startTime,
            endTime
        )

        var totalTime: Long = 0
        for (usageStats in stats) {
            if (usageStats.packageName == packageName) {
                totalTime += usageStats.totalTimeInForeground
            }
        }
        return totalTime
    }
}