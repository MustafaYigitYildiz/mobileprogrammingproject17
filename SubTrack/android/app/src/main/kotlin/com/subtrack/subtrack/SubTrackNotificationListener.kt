package com.subtrack.subtrack

import android.app.Notification
import android.content.Context
import android.content.pm.PackageManager
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject

/**
 * Collects notifications that look like card charges (they contain an amount,
 * e.g. "AMAZON PRIME 79,00 TL harcama"). Android only lets apps see the
 * notifications that are still in the notification shade plus new ones,
 * so this reads the current ones when it connects and keeps every new one.
 * Everything stays on the phone (SharedPreferences).
 */
class SubTrackNotificationListener : NotificationListenerService() {
    override fun onListenerConnected() {
        super.onListenerConnected()
        try {
            activeNotifications?.forEach { NotificationStore.save(this, it) }
        } catch (_: Exception) {
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        NotificationStore.save(this, sbn)
    }
}

object NotificationStore {
    private const val PREFS = "subtrack_notifications"
    private const val KEY = "items"
    private const val MAX = 400
    private val money = Regex("""\d[\d.,]*\s?(TL|₺|TRY|USD|EUR|GBP|\$|€|£)|(₺|\$|€|£)\s?\d""", RegexOption.IGNORE_CASE)

    @Synchronized
    fun save(ctx: Context, sbn: StatusBarNotification) {
        if (sbn.packageName == ctx.packageName) return
        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
        val text = (extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT))?.toString() ?: ""
        val all = "$title $text"
        if (!money.containsMatchIn(all)) return

        val prefs = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val arr = JSONArray(prefs.getString(KEY, "[]"))
        val id = "${sbn.packageName}:${sbn.postTime}:${all.hashCode()}"
        for (i in 0 until arr.length()) {
            if (arr.getJSONObject(i).optString("id") == id) return
        }
        arr.put(
            JSONObject()
                .put("id", id)
                .put("package", sbn.packageName)
                .put("app", appLabel(ctx, sbn.packageName))
                .put("title", title)
                .put("text", text)
                .put("time", sbn.postTime)
        )
        val trimmed = JSONArray()
        val start = maxOf(0, arr.length() - MAX)
        for (i in start until arr.length()) trimmed.put(arr.get(i))
        prefs.edit().putString(KEY, trimmed.toString()).apply()
    }

    fun all(ctx: Context): String =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, "[]") ?: "[]"

    fun clear(ctx: Context) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().remove(KEY).apply()
    }

    private fun appLabel(ctx: Context, pkg: String): String = try {
        val pm = ctx.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(pkg, PackageManager.GET_META_DATA)).toString()
    } catch (_: Exception) {
        pkg
    }
}
