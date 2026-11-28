package com.example.gamingpanel

import android.content.Context
import android.content.pm.PackageManager
import android.provider.Settings
import rikka.shizuku.Shizuku

data class SystemSetupStatus(
    val isShizukuInstalled: Boolean = false,
    val isShizukuRunning: Boolean = false,
    val hasShizukuPermission: Boolean = false,
    val isDevOptionsEnabled: Boolean = false,
    val isUsbDebuggingEnabled: Boolean = false,
    val isWirelessDebuggingEnabled: Boolean = false
)

object ShizukuHelper {
    private const val SHIZUKU_PKG = "moe.shizuku.privileged.api"

    fun getStatus(context: Context): SystemSetupStatus {
        val installed = try {
            context.packageManager.getPackageInfo(SHIZUKU_PKG, 0)
            true
        } catch (e: PackageManager.NameNotFoundException) {
            false
        }

        val running = try {
            Shizuku.pingBinder()
        } catch (e: Exception) {
            false
        }

        val granted = if (running) {
            try {
                Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
            } catch (e: Exception) {
                false
            }
        } else false

        val cr = context.contentResolver
        val devOpts = Settings.Global.getInt(cr, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1
        val usbDebug = Settings.Global.getInt(cr, Settings.Global.ADB_ENABLED, 0) == 1
        val wirelessDebug = Settings.Global.getInt(cr, "adb_wifi_enabled", 0) == 1

        return SystemSetupStatus(
            isShizukuInstalled = installed,
            isShizukuRunning = running,
            hasShizukuPermission = granted,
            isDevOptionsEnabled = devOpts,
            isUsbDebuggingEnabled = usbDebug,
            isWirelessDebuggingEnabled = wirelessDebug
        )
    }

    fun requestPermission(requestCode: Int = 1001) {
        if (Shizuku.pingBinder() && Shizuku.checkSelfPermission() != PackageManager.PERMISSION_GRANTED) {
            Shizuku.requestPermission(requestCode)
        }
    }
}
