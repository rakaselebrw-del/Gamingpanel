package com.example.gamingpanel

import android.app.*
import android.content.Intent
import android.content.pm.ServiceInfo
import android.database.ContentObserver
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.flow.MutableStateFlow

object UsbMonitorState {
    val isRunning = MutableStateFlow(false)
}

class UsbDebugMonitorService : Service() {

    companion object {
        const val NOTIF_ID = 2
        const val ALERT_NOTIF_ID = 3
        const val CHANNEL_MONITOR = "usb_debug_monitor_channel"
        const val CHANNEL_ALERT = "usb_debug_alert_channel"
        const val ACTION_REFRESH = "com.example.gamingpanel.ACTION_REFRESH_USB"
        const val ACTION_STOP = "com.example.gamingpanel.ACTION_STOP_USB"
    }

    private var lastStatus: SystemSetupStatus? = null

    private val settingsObserver = object : ContentObserver(Handler(Looper.getMainLooper())) {
        override fun onChange(selfChange: Boolean) {
            super.onChange(selfChange)
            checkAndNotifyStatus(sendAlert = true)
        }
    }

    override fun onCreate() {
        super.onCreate()
        UsbMonitorState.isRunning.value = true
        createNotificationChannels()

        val initialNotif = buildMonitorNotification(ShizukuHelper.getStatus(this))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIF_ID, initialNotif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIF_ID, initialNotif)
        }

        // Pantau perubahan Opsi Pengembang, USB Debugging, & Wireless Debugging
        listOf(
            Settings.Global.getUriFor(Settings.Global.DEVELOPMENT_SETTINGS_ENABLED),
            Settings.Global.getUriFor(Settings.Global.ADB_ENABLED),
            Settings.Global.getUriFor("adb_wifi_enabled")
        ).forEach { uri ->
            uri?.let { contentResolver.registerContentObserver(it, false, settingsObserver) }
        }

        lastStatus = ShizukuHelper.getStatus(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_REFRESH -> checkAndNotifyStatus(sendAlert = false)
            else -> checkAndNotifyStatus(sendAlert = false)
        }
        return START_STICKY
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_MONITOR,
                    "Monitor USB Debugging",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Menampilkan status USB Debugging & Shizuku secara real-time"
                }
            )
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ALERT,
                    "Peringatan Status USB Debugging",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Notifikasi instan saat USB/Wireless Debugging berubah"
                }
            )
        }
    }

    private fun checkAndNotifyStatus(sendAlert: Boolean) {
        val current = ShizukuHelper.getStatus(this)
        val nm = getSystemService(NotificationManager::class.java)
        nm.notify(NOTIF_ID, buildMonitorNotification(current))

        if (sendAlert && lastStatus != null && lastStatus != current) {
            val alertText = buildString {
                if (lastStatus?.isUsbDebuggingEnabled != current.isUsbDebuggingEnabled) {
                    append("USB Debugging sekarang ${if (current.isUsbDebuggingEnabled) "AKTIF" else "MATI"}. ")
                }
                if (lastStatus?.isWirelessDebuggingEnabled != current.isWirelessDebuggingEnabled) {
                    append("Wireless Debugging sekarang ${if (current.isWirelessDebuggingEnabled) "AKTIF" else "MATI"}.")
                }
            }.trim()

            if (alertText.isNotEmpty()) {
                val alertNotif = NotificationCompat.Builder(this, CHANNEL_ALERT)
                    .setSmallIcon(android.R.drawable.stat_sys_data_bluetooth)
                    .setContentTitle("Perubahan Status Debugging")
                    .setContentText(alertText)
                    .setPriority(NotificationCompat.PRIORITY_HIGH)
                    .setAutoCancel(true)
                    .build()
                nm.notify(ALERT_NOTIF_ID, alertNotif)
            }
        }
        lastStatus = current
    }

    private fun buildMonitorNotification(status: SystemSetupStatus): Notification {
        val devIntent = Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
        val devPending = PendingIntent.getActivity(
            this, 10, devIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val refreshIntent = Intent(this, UsbDebugMonitorService::class.java).apply {
            action = ACTION_REFRESH
        }
        val refreshPending = PendingIntent.getService(
            this, 11, refreshIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val appIntent = Intent(this, MainActivity::class.java)
        val appPending = PendingIntent.getActivity(
            this, 12, appIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val usbTxt = if (status.isUsbDebuggingEnabled) "AKTIF" else "MATI"
        val wifiTxt = if (status.isWirelessDebuggingEnabled) "AKTIF" else "MATI"
        val shizukuTxt = if (status.isShizukuRunning) "AKTIF" else "MATI"

        val summary = "USB: $usbTxt • Wireless: $wifiTxt • Shizuku: $shizukuTxt"

        return NotificationCompat.Builder(this, CHANNEL_MONITOR)
            .setSmallIcon(android.R.drawable.ic_menu_manage)
            .setContentTitle("Status USB Debugging & Shizuku")
            .setContentText(summary)
            .setStyle(
                NotificationCompat.BigTextStyle().bigText(
                    "• Opsi Pengembang: ${if (status.isDevOptionsEnabled) "AKTIF" else "MATI"}\n" +
                    "• USB Debugging: $usbTxt\n" +
                    "• Wireless Debugging: $wifiTxt\n" +
                    "• Shizuku Service: $shizukuTxt"
                )
            )
            .setContentIntent(appPending)
            .addAction(android.R.drawable.ic_menu_preferences, "Pengaturan USB", devPending)
            .addAction(android.R.drawable.ic_popup_sync, "Refresh", refreshPending)
            .setOngoing(true)
            .build()
    }

    override fun onDestroy() {
        super.onDestroy()
        UsbMonitorState.isRunning.value = false
        try {
            contentResolver.unregisterContentObserver(settingsObserver)
        } catch (_: Exception) { }
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
