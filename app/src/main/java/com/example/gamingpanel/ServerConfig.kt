package com.example.gamingpanel

import android.content.Context

object ServerConfig {
    const val DEFAULT_SERVER_URL = "https://ym-panel-default-rtdb.asia-southeast1.firebasedatabase.app"

    private const val PREFS = "gaming_panel_server"
    private const val KEY_URL = "custom_server_url"

    fun getServerUrl(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val saved = prefs.getString(KEY_URL, "")?.trim().orEmpty()
        val raw = if (saved.isNotEmpty()) saved else DEFAULT_SERVER_URL
        return raw.trim().trimEnd('/')
    }

    fun saveServerUrl(context: Context, url: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_URL, url.trim().trimEnd('/'))
            .apply()
    }

    fun isConfigured(context: Context): Boolean {
        val url = getServerUrl(context)
        return url.startsWith("https://") && !url.contains("GANTI-URL-FIREBASE-ANDA")
    }
}
