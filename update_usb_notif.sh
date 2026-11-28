#!/data/data/com.termux/files/usr/bin/bash
set -e

# 1. Update AndroidManifest.xml (tambah UsbDebugMonitorService)
cat << 'EOF' > app/src/main/AndroidManifest.xml
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.SYSTEM_ALERT_WINDOW" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE" />
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_WIFI_STATE" />
    <uses-permission android:name="android.permission.CHANGE_WIFI_STATE" />
    <uses-permission android:name="android.permission.WAKE_LOCK" />

    <queries>
        <package android:name="moe.shizuku.privileged.api" />
        <package android.name="com.dts.freefireth" />
        <package android.name="com.dts.freefiremax" />
    </queries>

    <application
        android:allowBackup="true"
        android:label="Gaming Panel"
        android:theme="@android:style/Theme.Material.NoActionBar">

        <activity
            android:name=".MainActivity"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

        <provider
            android:name="rikka.shizuku.ShizukuProvider"
            android:authorities="${applicationId}.shizuku"
            android:enabled="true"
            android:exported="true"
            android:multiprocess="false"
            android:permission="android.permission.INTERACT_ACROSS_USERS_FULL" />

        <service
            android:name=".OverlayService"
            android:enabled="true"
            android:exported="false"
            android:foregroundServiceType="specialUse">
            <property
                android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
                android:value="Gaming crosshair and performance overlay" />
        </service>

        <service
            android:name=".UsbDebugMonitorService"
            android:enabled="true"
            android:exported="false"
            android:foregroundServiceType="specialUse">
            <property
                android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
                android:value="Monitor USB Debugging and Shizuku status notifications" />
        </service>
    </application>
</manifest>
EOF

# 2. Buat UsbDebugMonitorService.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/UsbDebugMonitorService.kt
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
EOF

# 3. Update MainActivity.kt (tambah izin notifikasi runtime & switch USB Debug Notifikasi)
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/MainActivity.kt
package com.example.gamingpanel

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import rikka.shizuku.Shizuku

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            GamingPanelApp()
        }
    }
}

val CardDark = Color(0xDD140B0E)
val RedAccent = Color(0xFFE51923)
val CyanAccent = Color(0xFF00B4D8)
val GoldAccent = Color(0xFFD4A017)
val GreenAccent = Color(0xFF0E5A2A)

fun hasNotificationPermission(context: Context): Boolean {
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    } else true
}

@Composable
fun GamingPanelApp() {
    val context = LocalContext.current
    var currentTab by remember { mutableIntStateOf(0) }
    var selectedCategory by remember { mutableStateOf("Boost") }
    var shizukuStatus by remember { mutableStateOf(ShizukuHelper.getStatus(context)) }

    LaunchedEffect(shizukuStatus.hasShizukuPermission) {
        if (shizukuStatus.hasShizukuPermission) {
            ShizukuShellManager.bind(context)
        }
    }

    DisposableEffect(Unit) {
        val listener = Shizuku.OnBinderReceivedListener {
            shizukuStatus = ShizukuHelper.getStatus(context)
        }
        val permListener = Shizuku.OnRequestPermissionResultListener { _, _ ->
            shizukuStatus = ShizukuHelper.getStatus(context)
        }
        Shizuku.addBinderReceivedListener(listener)
        Shizuku.addRequestPermissionResultListener(permListener)
        onDispose {
            Shizuku.removeBinderReceivedListener(listener)
            Shizuku.removeRequestPermissionResultListener(permListener)
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(
                Brush.verticalGradient(
                    listOf(Color(0xFF28080D), Color(0xFF100608), Color(0xFF070405))
                )
            )
    ) {
        Scaffold(
            containerColor = Color.Transparent,
            topBar = { TopPanelHeader() },
            bottomBar = {
                BottomNavBar(
                    selectedIndex = currentTab,
                    onSelect = { currentTab = it }
                )
            }
        ) { innerPadding ->
            Column(
                modifier = Modifier
                    .padding(innerPadding)
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp)
            ) {
                when (currentTab) {
                    0 -> HomeScreen(shizukuStatus)
                    1 -> FeatureScreen(
                        selectedCategory = selectedCategory,
                        onCategoryChange = { selectedCategory = it }
                    )
                    2 -> DeveloperScreen(
                        status = shizukuStatus,
                        onRefresh = { shizukuStatus = ShizukuHelper.getStatus(context) }
                    )
                }
                Spacer(Modifier.height(16.dp))
            }
        }
    }
}

@Composable
fun TopPanelHeader() {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .statusBarsPadding()
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(40.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(RedAccent),
                contentAlignment = Alignment.Center
            ) {
                Icon(Icons.Default.SportsEsports, null, tint = Color.White)
            }
            Spacer(Modifier.width(10.dp))
            Column {
                Text("GAMING PANEL • PRO", color = RedAccent, fontWeight = FontWeight.Bold, fontSize = 15.sp)
                Text("user • ${Build.MODEL}", color = CyanAccent, fontSize = 12.sp)
            }
        }
        Surface(color = RedAccent, shape = RoundedCornerShape(8.dp)) {
            Text(
                "DEV",
                color = Color.White,
                fontWeight = FontWeight.Bold,
                fontSize = 12.sp,
                modifier = Modifier.padding(horizontal = 12.dp, vertical = 4.dp)
            )
        }
    }
}

@Composable
fun PanelCard(borderColor: Color, content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(CardDark)
            .border(1.2.dp, borderColor, RoundedCornerShape(14.dp))
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
        content = content
    )
}

@Composable
fun FeatureScreen(selectedCategory: String, onCategoryChange: (String) -> Unit) {
    val categories = listOf("Boost", "Module Tambahan", "Layar", "Overlay", "Lab & Fun")
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        categories.forEach { cat ->
            val selected = cat == selectedCategory
            Surface(
                onClick = { onCategoryChange(cat) },
                shape = RoundedCornerShape(20.dp),
                color = if (selected) RedAccent else Color(0xFF1A1012),
                border = BorderStroke(1.dp, if (selected) RedAccent else Color(0xFF5A4520))
            ) {
                Text(
                    cat,
                    color = Color.White,
                    fontSize = 12.sp,
                    modifier = Modifier.padding(horizontal = 14.dp, vertical = 8.dp)
                )
            }
        }
    }

    when (selectedCategory) {
        "Boost" -> BoostTab()
        "Module Tambahan" -> ModulesTab()
        "Layar" -> DisplayTab()
        "Overlay" -> OverlayFeatureTab()
        else -> {
            PanelCard(GoldAccent) {
                Text("LAB & FUN", color = GoldAccent, fontWeight = FontWeight.Bold)
                Text("Area eksperimen fitur tambahan.", color = Color.LightGray, fontSize = 13.sp)
            }
        }
    }
}

@Composable
fun OverlayFeatureTab() {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val prefs = remember { context.getSharedPreferences("gaming_panel_prefs", Context.MODE_PRIVATE) }

    val config by OverlayStateHolder.config.collectAsState()
    var hudNote by remember { mutableStateOf(prefs.getString("hud_note", "") ?: "") }
    var introVideoUri by remember { mutableStateOf(prefs.getString("intro_video", "") ?: "") }

    val videoPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri: Uri? ->
        uri?.let {
            prefs.edit().putString("intro_video", it.toString()).apply()
            introVideoUri = it.toString()
            Toast.makeText(context, "Video intro tersimpan", Toast.LENGTH_SHORT).show()
        }
    }

    fun updateOverlay(newConfig: OverlayConfig) {
        if ((newConfig.showCrosshair || newConfig.showMonitor || newConfig.showTimer) &&
            !Settings.canDrawOverlays(context)
        ) {
            Toast.makeText(context, "Aktifkan izin Tampil di Atas Aplikasi Lain", Toast.LENGTH_LONG).show()
            context.startActivity(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:${context.packageName}"))
            )
            return
        }
        OverlayStateHolder.config.value = newConfig
        val intent = Intent(context, OverlayService::class.java)
        if (newConfig.showCrosshair || newConfig.showMonitor || newConfig.showTimer) {
            ContextCompat.startForegroundService(context, intent)
        }
    }

    PanelCard(GoldAccent) {
        OverlaySwitchRow("Monitoring Performa (RAM/Suhu/Hz)", config.showMonitor) {
            updateOverlay(config.copy(showMonitor = it))
        }
        OverlaySwitchRow("Crosshair di Game", config.showCrosshair) {
            updateOverlay(config.copy(showCrosshair = it))
        }

        Text("Size Crosshair: ${config.crosshairSizePercent.toInt()}%", color = RedAccent, fontSize = 13.sp)
        Slider(
            value = config.crosshairSizePercent,
            onValueChange = { updateOverlay(config.copy(crosshairSizePercent = it)) },
            valueRange = 10f..100f
        )

        Text("Posisi X: ${config.offsetX} | Y: ${config.offsetY}", color = RedAccent, fontSize = 13.sp)
        Slider(value = config.offsetX.toFloat(), onValueChange = { updateOverlay(config.copy(offsetX = it.toInt())) }, valueRange = -200f..200f)
        Slider(value = config.offsetY.toFloat(), onValueChange = { updateOverlay(config.copy(offsetY = it.toInt())) }, valueRange = -200f..200f)

        Text("Warna Crosshair", color = RedAccent, fontSize = 13.sp)
        val palette = listOf(Color.Red, Color.Green, Color.Yellow, Color.White, Color.Cyan, Color.Black)
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            palette.forEach { c ->
                val isSelected = config.crosshairColor == c.toArgb()
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .height(34.dp)
                        .background(c)
                        .border(if (isSelected) 2.dp else 1.dp, if (isSelected) GoldAccent else Color.DarkGray)
                        .clickable { updateOverlay(config.copy(crosshairColor = c.toArgb())) }
                )
            }
        }

        Text("Model Crosshair (6 Gaya)", color = RedAccent, fontSize = 13.sp)
        for (row in CrosshairStyle.entries.chunked(3)) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { style ->
                    val selected = config.crosshairStyle == style
                    OutlinedButton(
                        onClick = { updateOverlay(config.copy(crosshairStyle = style)) },
                        modifier = Modifier.weight(1f),
                        shape = RoundedCornerShape(8.dp),
                        border = BorderStroke(1.dp, if (selected) RedAccent else Color(0xFF443333)),
                        colors = ButtonDefaults.outlinedButtonColors(
                            containerColor = if (selected) RedAccent.copy(alpha = 0.2f) else Color.Transparent
                        ),
                        contentPadding = PaddingValues(4.dp)
                    ) {
                        Text(style.label, color = Color.White, fontSize = 10.sp)
                    }
                }
            }
        }
    }

    PanelCard(RedAccent) {
        Text("FITUR FINAL (TIMER & CATATAN HUD)", color = CyanAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        OverlaySwitchRow("Floating Timer / Stopwatch (Tap=Play, Tahan=Reset)", config.showTimer) {
            updateOverlay(config.copy(showTimer = it))
        }

        OutlinedTextField(
            value = hudNote,
            onValueChange = { hudNote = it },
            placeholder = { Text("Simpan kode HUD / catatan sensi di sini...", color = Color.Gray, fontSize = 13.sp) },
            modifier = Modifier.fillMaxWidth(),
            colors = OutlinedTextFieldDefaults.colors(
                focusedTextColor = Color.White,
                unfocusedTextColor = Color.White,
                focusedBorderColor = GoldAccent,
                unfocusedBorderColor = Color(0xFF554422)
            )
        )

        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedButton(
                onClick = {
                    prefs.edit().putString("hud_note", hudNote).apply()
                    Toast.makeText(context, "Catatan disimpan", Toast.LENGTH_SHORT).show()
                },
                modifier = Modifier.weight(1f),
                border = BorderStroke(1.dp, RedAccent),
                shape = RoundedCornerShape(8.dp)
            ) {
                Text("SIMPAN CATATAN", color = Color.White, fontSize = 11.sp)
            }
            OutlinedButton(
                onClick = {
                    clipboard.setText(AnnotatedString(hudNote))
                    Toast.makeText(context, "Disalin ke clipboard", Toast.LENGTH_SHORT).show()
                },
                modifier = Modifier.weight(1f),
                border = BorderStroke(1.dp, CyanAccent),
                shape = RoundedCornerShape(8.dp)
            ) {
                Text("SALIN", color = Color.White, fontSize = 11.sp)
            }
        }

        OutlinedButton(
            onClick = {
                updateOverlay(OverlayConfig())
                Toast.makeText(context, "Semua setelan overlay direset", Toast.LENGTH_SHORT).show()
            },
            modifier = Modifier.fillMaxWidth(),
            border = BorderStroke(1.dp, GoldAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("RESET AMAN SEMUA SETELAN SISTEM", color = Color.White, fontSize = 11.sp)
        }

        OutlinedButton(
            onClick = { videoPicker.launch(arrayOf("video/mp4")) },
            modifier = Modifier.fillMaxWidth(),
            border = BorderStroke(1.dp, GoldAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("PILIH VIDEO INTRO MASUK GAME (.MP4)", color = Color.White, fontSize = 11.sp)
        }

        if (introVideoUri.isNotEmpty()) {
            OutlinedButton(
                onClick = {
                    prefs.edit().remove("intro_video").apply()
                    introVideoUri = ""
                },
                modifier = Modifier.fillMaxWidth(),
                border = BorderStroke(1.dp, Color.Gray),
                shape = RoundedCornerShape(8.dp)
            ) {
                Text("PAKAI ANIMASI BAWAAN (HAPUS VIDEO MP4)", color = Color.White, fontSize = 11.sp)
            }
        }
    }
}

@Composable
fun DeveloperScreen(status: SystemSetupStatus, onRefresh: () -> Unit) {
    val context = LocalContext.current
    var notifGranted by remember { mutableStateOf(hasNotificationPermission(context)) }
    val usbMonitorRunning by UsbMonitorState.isRunning.collectAsState()

    val notifPermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        notifGranted = granted
        if (granted) {
            ContextCompat.startForegroundService(context, Intent(context, UsbDebugMonitorService::class.java))
            Toast.makeText(context, "Notifikasi Monitor USB Debugging aktif", Toast.LENGTH_SHORT).show()
        } else {
            Toast.makeText(context, "Izin notifikasi ditolak! Aktifkan di Pengaturan Aplikasi.", Toast.LENGTH_LONG).show()
        }
    }

    PanelCard(RedAccent) {
        val statusText = when {
            status.hasShizukuPermission -> "Status Shizuku: Terhubung & Diizinkan"
            status.isShizukuRunning -> "Status Shizuku: Berjalan, belum diizinkan"
            status.isShizukuInstalled -> "Status Shizuku: Terinstal, belum berjalan"
            else -> "Status Shizuku: Belum Terinstal"
        }
        Text(statusText, color = CyanAccent, fontSize = 14.sp)

        Button(
            onClick = {
                if (status.isShizukuRunning) {
                    ShizukuHelper.requestPermission()
                } else {
                    val launch = context.packageManager.getLaunchIntentForPackage("moe.shizuku.privileged.api")
                    if (launch != null) context.startActivity(launch)
                    else Toast.makeText(context, "Install aplikasi Shizuku terlebih dahulu", Toast.LENGTH_SHORT).show()
                }
            },
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = RedAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("HUBUNGKAN / MINTA IZIN SHIZUKU", color = Color.White, fontWeight = FontWeight.Bold)
        }

        Text(
            "Perangkat: ${Build.MANUFACTURER} ${Build.MODEL}\n" +
                "Android: ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})\n" +
                "ABI: ${Build.SUPPORTED_ABIS.firstOrNull() ?: "-"} | Build: ${Build.DISPLAY}",
            color = Color.LightGray, fontSize = 12.sp
        )
    }

    PanelCard(CyanAccent) {
        Text("USB DEBUGGING & SHIZUKU SETUP", color = CyanAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        Text("• Opsi Pengembang : ${if (status.isDevOptionsEnabled) "AKTIF ●" else "MATI ○"}", color = Color.White, fontSize = 12.sp)
        Text("• USB Debugging : ${if (status.isUsbDebuggingEnabled) "AKTIF ●" else "MATI ○"}", color = Color.White, fontSize = 12.sp)
        Text("• Wireless Debug : ${if (status.isWirelessDebuggingEnabled) "AKTIF ●" else "MATI ○"}", color = Color.White, fontSize = 12.sp)
        Text("• Shizuku Service : ${if (status.isShizukuRunning) "AKTIF ●" else "MATI ○"}", color = Color.White, fontSize = 12.sp)
        Text("• Izin Notifikasi : ${if (notifGranted) "DIIZINKAN ●" else "BELUM ○"}", color = GoldAccent, fontSize = 12.sp)

        OverlaySwitchRow("Notifikasi Monitor USB Debugging (Real-time)", usbMonitorRunning) { enable ->
            if (enable) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasNotificationPermission(context)) {
                    notifPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                } else {
                    ContextCompat.startForegroundService(context, Intent(context, UsbDebugMonitorService::class.java))
                }
            } else {
                context.stopService(Intent(context, UsbDebugMonitorService::class.java))
            }
        }

        if (!notifGranted && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            OutlinedButton(
                onClick = { notifPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS) },
                modifier = Modifier.fillMaxWidth(),
                border = BorderStroke(1.dp, RedAccent),
                shape = RoundedCornerShape(8.dp)
            ) {
                Text("MINTA IZIN NOTIFIKASI ANDROID", color = Color.White, fontSize = 12.sp)
            }
        }

        OutlinedButton(
            onClick = { context.startActivity(Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)) },
            modifier = Modifier.fillMaxWidth(),
            border = BorderStroke(1.dp, GoldAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("BUKA PENGATURAN USB DEBUGGING", color = Color.White, fontSize = 12.sp)
        }

        OutlinedButton(
            onClick = {
                onRefresh()
                notifGranted = hasNotificationPermission(context)
                if (usbMonitorRunning) {
                    context.startService(
                        Intent(context, UsbDebugMonitorService::class.java).apply {
                            action = UsbDebugMonitorService.ACTION_REFRESH
                        }
                    )
                }
            },
            modifier = Modifier.fillMaxWidth(),
            border = BorderStroke(1.dp, CyanAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("TES KONEKSI MODULE & REFRESH STATUS", color = Color.White, fontSize = 12.sp)
        }
    }

    PanelCard(GoldAccent) {
        Text("DEVELOPER & SUPPORT TEAM", color = GoldAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        Button(
            onClick = { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://wa.me/6285196233387"))) },
            modifier = Modifier.fillMaxWidth(),
            colors = ButtonDefaults.buttonColors(containerColor = GreenAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("WHATSAPP DEVELOPER", color = Color.White, fontWeight = FontWeight.Bold)
        }
        OutlinedButton(
            onClick = { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://www.tiktok.com/@username"))) },
            modifier = Modifier.fillMaxWidth(),
            border = BorderStroke(1.dp, RedAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("TIKTOK OFFICIAL", color = Color.White)
        }
    }
}

@Composable
fun OverlaySwitchRow(label: String, checked: Boolean, onCheckedChange: (Boolean) -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(label, color = Color.White, fontSize = 13.sp, modifier = Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onCheckedChange)
    }
}

@Composable
fun BottomNavBar(selectedIndex: Int, onSelect: (Int) -> Unit) {
    val items = listOf(
        "Home" to Icons.Default.Home,
        "Feature" to Icons.Default.Bolt,
        "Developer" to Icons.Default.Settings
    )
    NavigationBar(containerColor = Color(0xFF100709)) {
        items.forEachIndexed { index, (title, icon) ->
            val selected = index == selectedIndex
            NavigationBarItem(
                selected = selected,
                onClick = { onSelect(index) },
                icon = { Icon(icon, contentDescription = title) },
                label = { Text(title, fontSize = 11.sp) },
                colors = NavigationBarItemDefaults.colors(
                    selectedIconColor = GoldAccent,
                    selectedTextColor = Color.White,
                    indicatorColor = RedAccent.copy(alpha = 0.25f),
                    unselectedIconColor = Color.Gray,
                    unselectedTextColor = Color.Gray
                )
            )
        }
    }
}
EOF

git add -A
git commit -m "Tambah fitur USB Debugging dengan notifikasi"
git push -u origin main --force
echo "BERHASIL UPLOAD KE GITHUB!"
