package com.yourcompany.appblocker

import android.content.Context
import android.content.Intent
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.Calendar
import java.util.concurrent.TimeUnit

class DailyResetWorker(context: Context, workerParams: WorkerParameters) : Worker(context, workerParams) {

    override fun doWork(): Result {
        // ১. রাত ১২টা বাজলে BlockActivity (লক স্ক্রিন) বন্ধ করার সিগন্যাল পাঠানো
        val intent = Intent("com.yourcompany.appblocker.RESET_LOCK")
        intent.setPackage(applicationContext.packageName)
        applicationContext.sendBroadcast(intent)

        // ২. আগামীকালের রাত ১২টার জন্য আবার নতুন করে শিডিউল করা
        scheduleNextReset(applicationContext)

        return Result.success()
    }

    companion object {
        fun scheduleNextReset(context: Context) {
            val currentDate = Calendar.getInstance()
            val dueDate = Calendar.getInstance()

            // সময় সেট করা: আগামীকালের রাত ১২:০০ AM
            dueDate.set(Calendar.HOUR_OF_DAY, 0)
            dueDate.set(Calendar.MINUTE, 0)
            dueDate.set(Calendar.SECOND, 0)
            dueDate.set(Calendar.MILLISECOND, 0)
            dueDate.add(Calendar.DAY_OF_MONTH, 1)

            val timeDiff = dueDate.timeInMillis - currentDate.timeInMillis

            val resetWorkRequest = OneTimeWorkRequestBuilder<DailyResetWorker>()
                .setInitialDelay(timeDiff, TimeUnit.MILLISECONDS)
                .build()

            // ব্যাকগ্রাউন্ড টাস্কটি সিস্টেমে যুক্ত করা
            WorkManager.getInstance(context).enqueue(resetWorkRequest)
        }
    }
}