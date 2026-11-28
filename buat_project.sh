#!/data/data/com.termux/files/usr/bin/bash
set -e

mkdir -p .github/workflows
mkdir -p app/src/main/aidl/com/example/gamingpanel
mkdir -p app/src/main/java/com/example/gamingpanel

# 1. gradle.properties
cat << 'EOF' > gradle.properties
org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8
android.useAndroidX=true
kotlin.code.style=official
android.nonTransitiveRClass=true
EOF

# 2. settings.gradle.kts
cat << 'EOF' > settings.gradle.kts
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "GamingPanel"
include(":app")
EOF

# 3. build.gradle.kts (Root)
cat << 'EOF' > build.gradle.kts
plugins {
    id("com.android.application") version "8.7.3" apply false
    id("org.jetbrains.kotlin.android") version "2.0.21" apply false
    id("org.jetbrains.kotlin.plugin.compose") version "2.0.21" apply false
}
EOF

# 4. app/build.gradle.kts
cat << 'EOF' > app/build.gradle.kts
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.example.gamingpanel"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.example.gamingpanel"
        minSdk = 26
        targetSdk = 35
        versionCode = 1
        versionName = "1.0"
    }

    buildFeatures {
        compose = true
        aidl = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    val composeBom = platform("androidx.compose:compose-bom:2024.10.01")
    implementation(composeBom)
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.7")
    implementation("androidx.core:core-ktx:1.15.0")

    val shizukuVersion = "13.1.5"
    implementation("dev.rikka.shizuku:api:$shizukuVersion")
    implementation("dev.rikka.shizuku:provider:$shizukuVersion")
}
EOF

# 5. AndroidManifest.xml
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
        <package android:name="com.dts.freefireth" />
        <package android:name="com.dts.freefiremax" />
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
    </application>
</manifest>
EOF

# 6. IShellService.aidl
cat << 'EOF' > app/src/main/aidl/com/example/gamingpanel/IShellService.aidl
package com.example.gamingpanel;

interface IShellService {
    String runCommand(String cmd);
    void destroy();
}
EOF

# 7. ShizukuHelper.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/ShizukuHelper.kt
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
EOF

# 8. ShizukuShellManager.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/ShizukuShellManager.kt
package com.example.gamingpanel

import android.content.ComponentName
import android.content.Context
import android.content.ServiceConnection
import android.content.pm.PackageManager
import android.os.IBinder
import androidx.annotation.Keep
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import rikka.shizuku.Shizuku
import java.io.BufferedReader
import java.io.InputStreamReader
import kotlin.system.exitProcess

@Keep
class ShizukuShellService : IShellService.Stub() {
    override fun runCommand(cmd: String): String {
        return try {
            val process = Runtime.getRuntime().exec(arrayOf("sh", "-c", cmd))
            val out = BufferedReader(InputStreamReader(process.inputStream)).readText()
            val err = BufferedReader(InputStreamReader(process.errorStream)).readText()
            process.waitFor()
            if (err.isNotBlank()) "$out\n$err".trim() else out.trim()
        } catch (e: Exception) {
            "Error: ${e.message}"
        }
    }

    override fun destroy() {
        exitProcess(0)
    }
}

object ShizukuShellManager {
    private var shellService: IShellService? = null
    private var isBound = false

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) {
            shellService = IShellService.Stub.asInterface(service)
            isBound = true
        }
        override fun onServiceDisconnected(name: ComponentName?) {
            shellService = null
            isBound = false
        }
    }

    fun bind(context: Context) {
        if (isBound) return
        if (!Shizuku.pingBinder() || Shizuku.checkSelfPermission() != PackageManager.PERMISSION_GRANTED) return

        val args = Shizuku.UserServiceArgs(
            ComponentName(context.packageName, ShizukuShellService::class.java.name)
        )
            .daemon(false)
            .processNameSuffix("shell_service")
            .debuggable(false)
            .version(1)

        Shizuku.bindUserService(args, connection)
    }

    suspend fun exec(context: Context, command: String): Result<String> = withContext(Dispatchers.IO) {
        if (!Shizuku.pingBinder()) {
            return@withContext Result.failure(IllegalStateException("Shizuku belum berjalan"))
        }
        if (Shizuku.checkSelfPermission() != PackageManager.PERMISSION_GRANTED) {
            return@withContext Result.failure(IllegalStateException("Izin Shizuku belum diberikan"))
        }
        if (shellService == null) {
            bind(context)
            return@withContext Result.failure(IllegalStateException("Menghubungkan service Shizuku, coba klik lagi."))
        }
        return@withContext try {
            val output = shellService!!.runCommand(command)
            Result.success(output.ifBlank { "Berhasil dijalankan" })
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
}
EOF

# 9. OverlayService.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/OverlayService.kt
package com.example.gamingpanel

import android.annotation.SuppressLint
import android.app.*
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.*
import android.hardware.display.DisplayManager
import android.os.*
import android.view.*
import android.widget.TextView
import androidx.core.app.NotificationCompat
import kotlinx.coroutines.flow.MutableStateFlow
import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

enum class CrosshairStyle(val label: String) {
    PLUS("PLUS (+)"),
    DOT("DOT (•)"),
    CIRCLE("CIRCLE (O)"),
    SILANG("SILANG (X)"),
    T_SHAPE("T-SHAPE"),
    SCOPE("SCOPE")
}

data class OverlayConfig(
    val showMonitor: Boolean = false,
    val showCrosshair: Boolean = false,
    val showTimer: Boolean = false,
    val crosshairSizePercent: Float = 40f,
    val offsetX: Int = 0,
    val offsetY: Int = 0,
    val crosshairColor: Int = Color.RED,
    val crosshairStyle: CrosshairStyle = CrosshairStyle.PLUS
)

object OverlayStateHolder {
    val config = MutableStateFlow(OverlayConfig())
}

class OverlayService : Service() {

    private lateinit var windowManager: WindowManager
    private var crosshairView: CrosshairCanvasView? = null
    private var monitorView: TextView? = null
    private var timerView: TextView? = null

    private val handler = Handler(Looper.getMainLooper())
    private var timerRunning = false
    private var elapsedSeconds = 0

    private val updateRunnable = object : Runnable {
        override fun run() {
            val cfg = OverlayStateHolder.config.value
            syncViews(cfg)
            if (cfg.showMonitor) updateMonitorText()
            if (cfg.showTimer && timerRunning) {
                elapsedSeconds++
                updateTimerText()
            }
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        startForegroundNotification()
        handler.post(updateRunnable)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        syncViews(OverlayStateHolder.config.value)
        return START_STICKY
    }

    private fun startForegroundNotification() {
        val channelId = "overlay_channel"
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(channelId, "Gaming Overlay", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val notif = NotificationCompat.Builder(this, channelId)
            .setContentTitle("Gaming Panel Aktif")
            .setContentText("Overlay sedang berjalan")
            .setSmallIcon(android.R.drawable.ic_menu_compass)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(1, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(1, notif)
        }
    }

    private fun syncViews(cfg: OverlayConfig) {
        if (cfg.showCrosshair) {
            if (crosshairView == null) {
                crosshairView = CrosshairCanvasView(this)
                val params = WindowManager.LayoutParams(
                    WindowManager.LayoutParams.WRAP_CONTENT,
                    WindowManager.LayoutParams.WRAP_CONTENT,
                    WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                        WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                    PixelFormat.TRANSLUCENT
                ).apply {
                    gravity = Gravity.CENTER
                    x = cfg.offsetX
                    y = cfg.offsetY
                }
                windowManager.addView(crosshairView, params)
            } else {
                val lp = crosshairView!!.layoutParams as WindowManager.LayoutParams
                lp.x = cfg.offsetX
                lp.y = cfg.offsetY
                windowManager.updateViewLayout(crosshairView, lp)
            }
            crosshairView?.updateConfig(cfg)
        } else {
            crosshairView?.let { windowManager.removeView(it) }
            crosshairView = null
        }

        if (cfg.showMonitor) {
            if (monitorView == null) {
                monitorView = createFloatingPill("RAM: -- | --°C | --Hz", 40, 120)
                windowManager.addView(monitorView, monitorView!!.layoutParams)
            }
        } else {
            monitorView?.let { windowManager.removeView(it) }
            monitorView = null
        }

        if (cfg.showTimer) {
            if (timerView == null) {
                timerView = createFloatingPill("00:00", 40, 220).apply {
                    setOnClickListener {
                        timerRunning = !timerRunning
                        updateTimerText()
                    }
                    setOnLongClickListener {
                        timerRunning = false
                        elapsedSeconds = 0
                        updateTimerText()
                        true
                    }
                }
                windowManager.addView(timerView, timerView!!.layoutParams)
                updateTimerText()
            }
        } else {
            timerView?.let { windowManager.removeView(it) }
            timerView = null
        }

        if (!cfg.showCrosshair && !cfg.showMonitor && !cfg.showTimer) {
            stopSelf()
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun createFloatingPill(initialText: String, startX: Int, startY: Int): TextView {
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = startX
            y = startY
        }

        return TextView(this).apply {
            text = initialText
            setTextColor(Color.WHITE)
            textSize = 12f
            setPadding(24, 12, 24, 12)
            setBackgroundColor(Color.argb(200, 18, 18, 22))
            layoutParams = params

            var initX = 0
            var initY = 0
            var touchX = 0f
            var touchY = 0f
            var isDragging = false

            setOnTouchListener { v, event ->
                when (event.action) {
                    MotionEvent.ACTION_DOWN -> {
                        initX = params.x
                        initY = params.y
                        touchX = event.rawX
                        touchY = event.rawY
                        isDragging = false
                        false
                    }
                    MotionEvent.ACTION_MOVE -> {
                        val dx = (event.rawX - touchX).toInt()
                        val dy = (event.rawY - touchY).toInt()
                        if (abs(dx) > 8 || abs(dy) > 8) {
                            isDragging = true
                            params.x = initX + dx
                            params.y = initY + dy
                            windowManager.updateViewLayout(v, params)
                        }
                        isDragging
                    }
                    else -> isDragging
                }
            }
        }
    }

    private fun updateMonitorText() {
        val am = getSystemService(ACTIVITY_SERVICE) as ActivityManager
        val mi = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mi)
        val freeGb = mi.availMem / (1024f * 1024f * 1024f)

        val batteryIntent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val temp = (batteryIntent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10f

        val dm = getSystemService(DISPLAY_SERVICE) as DisplayManager
        val hz = dm.getDisplay(Display.DEFAULT_DISPLAY)?.refreshRate?.roundToInt() ?: 60

        monitorView?.text = String.format(Locale.US, "Free RAM: %.1fGB | %.1f°C | %dHz", freeGb, temp, hz)
    }

    private fun updateTimerText() {
        val min = elapsedSeconds / 60
        val sec = elapsedSeconds % 60
        val icon = if (timerRunning) "▶" else "⏸"
        timerView?.text = String.format(Locale.US, "%s %02d:%02d", icon, min, sec)
    }

    override fun onDestroy() {
        super.onDestroy()
        handler.removeCallbacks(updateRunnable)
        crosshairView?.let { windowManager.removeView(it) }
        monitorView?.let { windowManager.removeView(it) }
        timerView?.let { windowManager.removeView(it) }
    }

    override fun onBind(intent: Intent?): IBinder? = null
}

class CrosshairCanvasView(context: android.content.Context) : View(context) {
    private var config = OverlayConfig()
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        strokeWidth = 5f
        style = Paint.Style.STROKE
    }

    fun updateConfig(newConfig: OverlayConfig) {
        config = newConfig
        paint.color = newConfig.crosshairColor
        requestLayout()
        invalidate()
    }

    override fun onMeasure(widthMeasureSpec: Int, heightMeasureSpec: Int) {
        val sizePx = (40 + (config.crosshairSizePercent * 1.8f)).roundToInt()
        setMeasuredDimension(sizePx, sizePx)
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        val cx = width / 2f
        val cy = height / 2f
        val r = (width / 2f) * 0.75f

        when (config.crosshairStyle) {
            CrosshairStyle.PLUS -> {
                paint.style = Paint.Style.STROKE
                canvas.drawLine(cx - r, cy, cx + r, cy, paint)
                canvas.drawLine(cx, cy - r, cx, cy + r, paint)
            }
            CrosshairStyle.DOT -> {
                paint.style = Paint.Style.FILL
                canvas.drawCircle(cx, cy, r * 0.25f, paint)
            }
            CrosshairStyle.CIRCLE -> {
                paint.style = Paint.Style.STROKE
                canvas.drawCircle(cx, cy, r * 0.65f, paint)
            }
            CrosshairStyle.SILANG -> {
                paint.style = Paint.Style.STROKE
                canvas.drawLine(cx - r, cy - r, cx + r, cy + r, paint)
                canvas.drawLine(cx + r, cy - r, cx - r, cy + r, paint)
            }
            CrosshairStyle.T_SHAPE -> {
                paint.style = Paint.Style.STROKE
                canvas.drawLine(cx - r, cy, cx + r, cy, paint)
                canvas.drawLine(cx, cy, cx, cy + r, paint)
            }
            CrosshairStyle.SCOPE -> {
                paint.style = Paint.Style.STROKE
                canvas.drawCircle(cx, cy, r * 0.7f, paint)
                canvas.drawLine(cx - r, cy, cx + r, cy, paint)
                canvas.drawLine(cx, cy - r, cx, cy + r, paint)
            }
        }
    }
}
EOF

# 10. HomeScreen.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/HomeScreen.kt
package com.example.gamingpanel

import android.content.Context
import android.widget.Toast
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
import kotlinx.coroutines.launch

data class GameItem(val name: String, val packageName: String)

@Composable
fun HomeScreen(status: SystemSetupStatus) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    val games = listOf(
        GameItem("Free Fire", "com.dts.freefireth"),
        GameItem("Free Fire MAX", "com.dts.freefiremax")
    )

    games.forEach { game ->
        PanelCard(RedAccent) {
            Text(game.name, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 15.sp)
            Text(game.packageName, color = Color.Gray, fontSize = 12.sp)

            Button(
                onClick = {
                    scope.launch {
                        boostAndLaunchGame(context, game.packageName, status.hasShizukuPermission)
                    }
                },
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors(containerColor = RedAccent),
                shape = RoundedCornerShape(8.dp)
            ) {
                Text("BOOST & BUKA GAME", color = Color.White, fontWeight = FontWeight.Bold)
            }
        }
    }
}

private suspend fun boostAndLaunchGame(context: Context, pkg: String, hasShizuku: Boolean) {
    if (hasShizuku) {
        ShizukuShellManager.exec(context, "am trim-memory $pkg RUNNING_LOW 2>/dev/null; cmd thermalservice reset 2>/dev/null")
    }
    val intent = context.packageManager.getLaunchIntentForPackage(pkg)
    if (intent != null) {
        Toast.makeText(context, "Boosting & Membuka Game...", Toast.LENGTH_SHORT).show()
        context.startActivity(intent)
    } else {
        Toast.makeText(context, "Game ($pkg) tidak terinstal di HP ini", Toast.LENGTH_SHORT).show()
    }
}
EOF

# 11. BoostTab.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/BoostTab.kt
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
EOF

# 12. ModulesTab.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/ModulesTab.kt
package com.example.gamingpanel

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
import kotlinx.coroutines.launch

@Composable
fun ModulesTab() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    fun runShizuku(cmd: String, successMsg: String) {
        scope.launch {
            val res = ShizukuShellManager.exec(context, cmd)
            val msg = res.fold(
                onSuccess = { "$successMsg\n$it".trim() },
                onFailure = { "Gagal: ${it.message}" }
            )
            Toast.makeText(context, msg, Toast.LENGTH_SHORT).show()
        }
    }

    PanelCard(GoldAccent) {
        Text("OPTIMASI ART / RUNTIME & FF MAX (ANTI STUTTER)", color = GoldAccent, fontWeight = FontWeight.Bold, fontSize = 12.sp)
        ModuleActionBtn("MODULE ROG PHONE 9 PRO (MAX FPS AMAN)", RedAccent) {
            runShizuku("cmd package compile -m speed -f com.dts.freefireth; cmd package compile -m speed -f com.dts.freefiremax", "Optimasi ART Speed selesai")
        }
        ModuleActionBtn("MODULE REDMAGIC 10 PRO (POWER + WIFI)", RedAccent) {
            runShizuku("settings put global wifi_sleep_policy 2; cmd power set-fixed-performance-mode-enabled true", "Performance Mode diaktifkan")
        }
        ModuleActionBtn("MODULE IQOO 13 ESPORTS (TOUCH + SPEED)", RedAccent) {
            runShizuku("settings put system pointer_speed 7; settings put global window_animation_scale 0.5", "Touch & Speed diterapkan")
        }
        ModuleActionBtn("RESET SEMUA KE STANDAR PABRIK", Color.Gray) {
            runShizuku("cmd power set-fixed-performance-mode-enabled false; settings put system pointer_speed 0; settings put global window_animation_scale 1.0", "Reset ke standar pabrik")
        }
    }

    PanelCard(RedAccent) {
        Text("TSX MODULE RUNNER (SHIZUKU)", color = RedAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        Text("Wajib ekstrak folder TSX/TweaksX ke /sdcard/TSX/TweaksX sebelum menjalankan!", color = Color.LightGray, fontSize = 11.sp)

        val scripts = listOf(
            "PASANG TWEAKSX-Y1 (NO RESO / DPI)" to "/sdcard/TSX/TweaksX/y1_noreso.sh",
            "PASANG TWEAKSX-Y1 (WITH RESO)" to "/sdcard/TSX/TweaksX/y1_reso.sh",
            "PASANG TWEAKSX-X2 (WITH RESO)" to "/sdcard/TSX/TweaksX/x2_reso.sh",
            "PASANG TWEAKSX-X3 (WITH RESO)" to "/sdcard/TSX/TweaksX/x3_reso.sh",
            "COPOT / RESET TSX (TWEAKSX-RESET)" to "/sdcard/TSX/TweaksX/reset.sh"
        )
        scripts.forEach { (label, path) ->
            ModuleActionBtn(label, if (label.contains("RESET")) Color.Gray else RedAccent) {
                runShizuku("if [ -f \"$path\" ]; then sh \"$path\"; else echo \"File tidak ditemukan: $path\"; fi", "Menjalankan $label")
            }
        }
    }

    PanelCard(CyanAccent) {
        Text("ANGLE GL DRIVER (FF BIASA & MAX)", color = CyanAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        Text("Gunakan driver ANGLE OpenGL ES (Vulkan) resmi Android untuk Free Fire Biasa & MAX.", color = Color.LightGray, fontSize = 11.sp)

        ModuleActionBtn("AKTIFKAN ANGLE DRIVER (FF BIASA / FFTH)", CyanAccent) {
            runShizuku(
                "settings put global angle_gl_driver_selection_pkgs com.dts.freefireth; " +
                    "settings put global angle_gl_driver_selection_values angle",
                "ANGLE Driver aktif untuk FF Biasa"
            )
        }
        ModuleActionBtn("AKTIFKAN ANGLE DRIVER (FF MAX)", CyanAccent) {
            runShizuku(
                "settings put global angle_gl_driver_selection_pkgs com.dts.freefiremax; " +
                    "settings put global angle_gl_driver_selection_values angle",
                "ANGLE Driver aktif untuk FF MAX"
            )
        }
        ModuleActionBtn("AKTIFKAN ANGLE (FF BIASA + FF MAX)", CyanAccent) {
            runShizuku(
                "settings put global angle_gl_driver_selection_pkgs com.dts.freefireth,com.dts.freefiremax; " +
                    "settings put global angle_gl_driver_selection_values angle,angle",
                "ANGLE Driver aktif untuk FF & FF MAX"
            )
        }
    }
}

@Composable
private fun ModuleActionBtn(text: String, borderColor: Color, onClick: () -> Unit) {
    OutlinedButton(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth(),
        border = BorderStroke(1.dp, borderColor),
        shape = RoundedCornerShape(8.dp)
    ) {
        Text(text, color = Color.White, fontSize = 11.sp)
    }
}
EOF

# 13. DisplayTab.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/DisplayTab.kt
package com.example.gamingpanel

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
import kotlinx.coroutines.launch

@Composable
fun DisplayTab() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    fun runWm(cmd: String) {
        scope.launch {
            val res = ShizukuShellManager.exec(context, cmd)
            Toast.makeText(context, res.getOrElse { "Gagal: ${it.message}" }, Toast.LENGTH_SHORT).show()
        }
    }

    PanelCard(RedAccent) {
        Text("RESOLUSI LAYAR (SHIZUKU)", color = RedAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        DisplayBtn("RESOLUSI RINGAN (720x1600)", RedAccent) { runWm("wm size 720x1600") }
        DisplayBtn("RESOLUSI HD+ (1080x2400)", RedAccent) { runWm("wm size 1080x2400") }
        DisplayBtn("RESET RESOLUSI STANDAR", Color.Gray) { runWm("wm size reset") }
    }

    PanelCard(CyanAccent) {
        Text("KEPADATAN LAYAR / DPI (SHIZUKU)", color = CyanAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        DisplayBtn("DPI LICIN / RESPONSIF (DPI 520)", CyanAccent) { runWm("wm density 520") }
        DisplayBtn("DPI EXTREME HEADSHOT (DPI 600)", CyanAccent) { runWm("wm density 600") }
        DisplayBtn("RESET DPI STANDAR PABRIK", Color.Gray) { runWm("wm density reset") }
    }

    PanelCard(GoldAccent) {
        Text("SKALA ANIMASI SISTEM", color = GoldAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        DisplayBtn("MATIKAN ANIMASI (0.0x)", GoldAccent) {
            runWm("settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0")
        }
        DisplayBtn("ANIMASI CEPAT (0.5x)", GoldAccent) {
            runWm("settings put global window_animation_scale 0.5; settings put global transition_animation_scale 0.5; settings put global animator_duration_scale 0.5")
        }
        DisplayBtn("RESET ANIMASI (1.0x)", Color.Gray) {
            runWm("settings put global window_animation_scale 1; settings put global transition_animation_scale 1; settings put global animator_duration_scale 1")
        }
    }

    var playStyle by remember { mutableStateOf("One Tap / Shotgun") }
    val styles = listOf("One Tap / Shotgun", "Spray / SMG", "All-Rounder (Balanced)")

    val sensResult = remember(playStyle) {
        when (playStyle) {
            "One Tap / Shotgun" -> "Lihat Sekeliling: 196\nRed Dot: 185\n2x Scope: 170\n4x Scope: 158\nAWM Scope: 110\nLihat Bebas: 165"
            "Spray / SMG" -> "Lihat Sekeliling: 182\nRed Dot: 190\n2x Scope: 178\n4x Scope: 168\nAWM Scope: 120\nLihat Bebas: 150"
            else -> "Lihat Sekeliling: 188\nRed Dot: 180\n2x Scope: 172\n4x Scope: 160\nAWM Scope: 115\nLihat Bebas: 155"
        }
    }

    PanelCard(CyanAccent) {
        Text("SENSITIVITY GENERATOR (FF)", color = CyanAccent, fontWeight = FontWeight.Bold, fontSize = 13.sp)
        Text("Pilih Gaya Main:", color = Color.LightGray, fontSize = 12.sp)
        styles.forEach { style ->
            OutlinedButton(
                onClick = { playStyle = style },
                modifier = Modifier.fillMaxWidth(),
                border = BorderStroke(1.dp, if (playStyle == style) CyanAccent else Color.DarkGray),
                shape = RoundedCornerShape(8.dp)
            ) {
                Text(style, color = if (playStyle == style) CyanAccent else Color.White, fontSize = 12.sp)
            }
        }
        Text(sensResult, color = Color.White, fontSize = 13.sp, lineHeight = 20.sp)
    }
}

@Composable
private fun DisplayBtn(text: String, borderColor: Color, onClick: () -> Unit) {
    OutlinedButton(
        onClick = onClick,
        modifier = Modifier.fillMaxWidth(),
        border = BorderStroke(1.dp, borderColor),
        shape = RoundedCornerShape(8.dp)
    ) {
        Text(text, color = Color.White, fontSize = 12.sp)
    }
}
EOF

# 14. MainActivity.kt
cat << 'EOF' > app/src/main/java/com/example/gamingpanel/MainActivity.kt
package com.example.gamingpanel

import android.content.Context
import android.content.Intent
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

        OutlinedButton(
            onClick = { context.startActivity(Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)) },
            modifier = Modifier.fillMaxWidth(),
            border = BorderStroke(1.dp, GoldAccent),
            shape = RoundedCornerShape(8.dp)
        ) {
            Text("BUKA PENGATURAN USB DEBUGGING", color = Color.White, fontSize = 12.sp)
        }

        OutlinedButton(
            onClick = onRefresh,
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

# 15. GitHub Actions Workflow untuk Auto-Build APK
cat << 'EOF' > .github/workflows/build-apk.yml
name: Build Android APK

on:
  push:
    branches: [ main, master ]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout Kode
        uses: actions/checkout@v4

      - name: Setup Java 17
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'

      - name: Setup Gradle
        uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: '8.10.2'

      - name: Build Debug APK
        run: gradle assembleDebug --no-daemon

      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: GamingPanel-APK
          path: app/build/outputs/apk/debug/app-debug.apk
EOF

echo "SELESAI! Semua file proyek berhasil dibuat."
