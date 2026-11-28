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
