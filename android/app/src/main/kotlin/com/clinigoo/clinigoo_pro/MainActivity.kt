package com.clinigoo.clinigoo_pro

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    /** Push notifications need a high importance channel to appear as a banner. */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                ALERTS_CHANNEL,
                "Notifications",
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
    }

    private companion object {
        // Must match SendPushNotification::ANDROID_CHANNEL on the server.
        const val ALERTS_CHANNEL = "clinigoo_alerts"
    }
}
