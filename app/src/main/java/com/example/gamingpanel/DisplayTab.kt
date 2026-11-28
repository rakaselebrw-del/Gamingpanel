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
