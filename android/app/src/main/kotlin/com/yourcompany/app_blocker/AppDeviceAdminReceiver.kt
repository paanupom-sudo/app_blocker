package com.yourcompany.appblocker

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent
import android.widget.Toast

class AppDeviceAdminReceiver : DeviceAdminReceiver() {
    
    override fun onEnabled(context: Context, intent: Intent) {
        Toast.makeText(context, "🛡️ Strict Mode Enabled! No escape now.", Toast.LENGTH_SHORT).show()
    }

    override fun onDisableRequested(context: Context, intent: Intent): CharSequence {
        
        // ১. দ্য আল্টিমেট ট্র্যাপ: ডিঅ্যাক্টিভেট বাটনে ক্লিক করার সাথে সাথেই ইউজারকে হোম স্ক্রিনে ছুড়ে ফেলবে
        val homeIntent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_HOME)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK
        }
        context.startActivity(homeIntent)

        // ২. সিস্টেমের জন্য একটি কড়া ওয়ার্নিং মেসেজ (যদি ইন্টেন্ট ফায়ার হতে ১ সেকেন্ড দেরি হয়)
        return "WARNING! STRICT MODE IS ACTIVE 🛑\n\nYou made a promise to yourself to reduce screen time. Go focus on your real life! You cannot disable this."
    }

    override fun onDisabled(context: Context, intent: Intent) {
        Toast.makeText(context, "Strict Mode Disabled", Toast.LENGTH_SHORT).show()
    }
}