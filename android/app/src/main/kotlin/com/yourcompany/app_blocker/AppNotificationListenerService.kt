package com.yourcompany.appblocker

import android.service.notification.NotificationListenerService

class AppNotificationListenerService : NotificationListenerService() {
    // This service just needs to exist so the system recognizes
    // that our app can request notification listener access.
    // You can optionally override onNotificationPosted() if needed later.
}