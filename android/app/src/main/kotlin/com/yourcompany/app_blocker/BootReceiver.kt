package com.yourcompany.appblocker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == "android.intent.action.QUICKBOOT_POWERON") {
            Log.d("AppBlocker", "Device rebooted. Restarting background services...")
            
            // ফোন রিস্টার্ট হওয়ার সাথে সাথে রাত ১২টার রিসেট টাস্কটি আবার নতুন করে চালু করে দেওয়া
            DailyResetWorker.scheduleNextReset(context)
            
            // বিঃদ্রঃ অ্যান্ড্রয়েড অপারেটিং সিস্টেম নিজে থেকেই Accessibility Service রিস্টার্ট করে নেয়, 
            // তাই সেটির জন্য আলাদা কোড লিখতে হয় না। 
        }
    }
}