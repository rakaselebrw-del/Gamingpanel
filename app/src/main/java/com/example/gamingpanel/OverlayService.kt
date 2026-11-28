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
