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
