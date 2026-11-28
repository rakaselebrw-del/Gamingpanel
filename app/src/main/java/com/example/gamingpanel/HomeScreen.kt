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
