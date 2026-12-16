package com.splitroom.app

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

    /**
     * The channel every push uses (functions/src/notify.ts sends channelId "splits").
     * High importance so payment requests show as heads-up notifications.
     */
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            "splits",
            "Payment requests and updates",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "New splits, payments to confirm, reminders and comments"
            enableVibration(true)
        }
        getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
    }
}
