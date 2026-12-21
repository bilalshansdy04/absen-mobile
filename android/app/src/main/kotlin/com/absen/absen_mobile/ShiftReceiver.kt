package com.absen.absen_mobile

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

class ShiftReceiver : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "shift_reminders"
        private const val ID = 903

        fun enabled(context: Context): Boolean {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(
                    CHANNEL, "Pengingat shift", NotificationManager.IMPORTANCE_HIGH
                ))
                if (manager.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE) return false
            }
            return Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled()
        }

        // Keep a single alarm. Android can defer it during battery saving.
        fun replace(context: Context, items: JSONArray) {
            val prefs = context.getSharedPreferences("shift", Context.MODE_PRIVATE)
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val alarm = PendingIntent.getBroadcast(context, ID, Intent(context, ShiftReceiver::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val plan = items.toString()
            if (prefs.getString("items", null) != plan) {
                (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(ID)
            }
            prefs.edit().putString("items", plan).apply()
            if (items.length() == 0) {
                manager.cancel(alarm)
                (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(ID)
                return
            }
            val next = items.getJSONObject(0).getLong("at")
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, alarm)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences("shift", Context.MODE_PRIVATE)
        val items = JSONArray(prefs.getString("items", "[]"))
        val future = JSONArray()
        val now = System.currentTimeMillis()
        var due: JSONObject? = null
        for (i in 0 until items.length()) {
            val item = items.getJSONObject(i)
            val at = item.getLong("at")
            if (at > now) future.put(item)
            else if (now <= item.getLong("until")) due = item
        }
        replace(context, future)
        val item = due ?: return
        if (!enabled(context)) return
        val open = PendingIntent.getActivity(context, ID, Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val incoming = item.getBoolean("incoming")
        val title = if (incoming) "Pengingat masuk" else "Pengingat pulang"
        val label = if (incoming) "Mulai shift" else "Akhir shift"
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            .setTimeoutAfter(30 * 60 * 1000L) else Notification.Builder(context)
        val notification = builder.setSmallIcon(R.drawable.ic_shift)
            .setContentTitle(title).setContentText("$label pukul ${item.getString("clock")} WIB. Buka aplikasi untuk presensi.")
            .setContentIntent(open).setAutoCancel(true).build()
        try {
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(ID, notification)
        } catch (_: SecurityException) {
            // Permission may have changed while the receiver was running.
        }
    }
}
