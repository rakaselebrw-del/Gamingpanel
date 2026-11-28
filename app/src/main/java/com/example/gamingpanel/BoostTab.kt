package com.example.gamingpanel

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.BatteryManager
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.net.InetSocketAddress
import java.net.Socket
import java.util.Locale

@Composable
fun BoostTab() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var sidePanelEnabled by remember { mutableStateOf(false) }
    var wifiLowLatency by remember { mutableStateOf(false) }
    var pingResult by remember { mutableStateOf("Ping Jaringan: Belum diuji") }
    var isTestingPing by remember { mutableStateOf(false) }
    val hwInfo = remember { readHardwareInfo(context) }

    val wifiManager = remember { context.applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager }
    var wifiLock by remember { mutableStateOf<WifiManager.WifiLock?>(null) }

    DisposableEffect(Unit) {
        onDispose {
            if (wifiLock?.isHeld == true) wifiLock?.release()
        }
    }

    PanelCard(GoldAccent) {
        OverlaySwitchRow("Game Panel Samping (HUD Melayang)", sidePanelEnabled) { enabled ->
            if (enabled && !Settings.canDrawOverlays(context)) {
                Toast.makeText(context, "Aktifkan izin Overlay terlebih dahulu", Toast.LENGTH_SHORT).show()
                context.startActivity(
                    Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${context.packageName}"))
                )
            } else {
                sidePanelEnabled = enabled
                if (enabled) ContextCompat.startForegroundService(context, Intent(context, OverlayService::class.java))
            }
        }

        OverlaySwitchRow("WiFi Stabilizer (Low Latency)", wifiLowLatency) { enabled ->
            wifiLowLatency = enabled
            if (enabled) {
                val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    WifiManager.WIFI_MODE_FULL_LOW_LATENCY
                } else {
                    @Suppress("DEPRECATION")
                    WifiManager.WIFI_MODE_FULL_HIGH_PERF
                }
                wifiLock = wifiManager.createWifiLock(mode, "GamingPanel:LowLatency").apply {
                    setReferenceCounted(false)
                    acquire()
                }
                Toast.makeText(context, "WiFi Low Latency aktif", Toast.LENGTH_SHORT).show()
            } else {
                if (wifiLock?.isHeld == true) wifiLock?.release()
                wifiLock = null
            }
        }
    }

    PanelCard(CyanAccent) {
        Text("PING TESTER & HARDWARE INFO", color = CyanAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        Text(pingResult, color = Color.White, fontSize = 13.sp)

        OutlinedButton(
            onClick = {
                if (!isTestingPing) {
                    isTestingPing = true
                    pingResult = "Mengukur latency ke server..."
                    scope.launch {
                        val ms = measureTcpLatency("1.1.1.1", 443)
                        pingResult = if (ms >= 0) "Ping Jaringan: ${ms} ms (Stabil)" else "Ping Gagal / Offline"
                        isTestingPing = false
                    }
                }
            },
            modifier = Modifier.fillMaxWidth(),
            border = BorderStroke(1.dp, CyanAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("CEK PING / LATENCY SEKARANG", color = Color.White, fontSize = 12.sp)
        }

        Text(hwInfo, color = Color.LightGray, fontSize = 12.sp, lineHeight = 18.sp)
    }
}

private suspend fun measureTcpLatency(host: String, port: Int): Long = withContext(Dispatchers.IO) {
    return@withContext try {
        val start = System.currentTimeMillis()
        Socket().use { socket ->
            socket.connect(InetSocketAddress(host, port), 3000)
        }
        System.currentTimeMillis() - start
    } catch (e: Exception) {
        -1L
    }
}

private fun readHardwareInfo(context: Context): String {
    val cores = Runtime.getRuntime().availableProcessors()
    val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
    val mi = ActivityManager.MemoryInfo()
    am.getMemoryInfo(mi)
    val availMb = mi.availMem / (1024 * 1024)
    val totalMb = mi.totalMem / (1024 * 1024)

    val batteryIntent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
    val level = batteryIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: 0
    val temp = (batteryIntent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10f
    val voltage = (batteryIntent?.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0) ?: 0) / 1000f

    return "CPU Cores: $cores Core\n" +
        "RAM Tersedia: $availMb MB / $totalMb MB\n" +
        "Baterai: $level% • Suhu: ${temp}°C • ${String.format(Locale.US, "%.2f", voltage)}V"
}
