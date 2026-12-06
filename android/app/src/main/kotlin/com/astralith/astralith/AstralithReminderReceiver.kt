package com.astralith.astralith

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import java.util.Calendar

class AstralithReminderReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "astralith_smart_reminders"
        const val CHANNEL_NAME = "Astralith Smart Reminders"
        const val PREFS_NAME = "astralith_reminders_prefs"
        const val EXTRA_TITLE = "reminder_title"
        const val EXTRA_BODY = "reminder_body"
        const val EXTRA_RESCHEDULE = "reminder_reschedule"
        const val REQUEST_DAILY_ALARM = 9501
        const val NOTIFICATION_ID = 9502
        const val UPDATE_NOTIFICATION_ID = 9503

        fun ensureChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_DEFAULT
                ).apply {
                    description = "Daily expense logging & bill due reminders"
                }
                manager.createNotificationChannel(channel)
            }
        }

        fun showNotification(
            context: Context,
            title: String,
            body: String,
            notificationId: Int = NOTIFICATION_ID
        ) {
            ensureChannel(context)
            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val contentIntent = if (launchIntent != null) {
                PendingIntent.getActivity(context, notificationId, launchIntent, pendingFlags)
            } else {
                null
            }

            val notification = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .apply {
                    if (contentIntent != null) setContentIntent(contentIntent)
                }
                .build()

            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(notificationId, notification)
        }

        fun scheduleNextDaily(
            context: Context,
            hour: Int,
            minute: Int,
            title: String,
            body: String,
            forceTomorrow: Boolean = false
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean("enabled", true)
                .putInt("hour", hour)
                .putInt("minute", minute)
                .putString("title", title)
                .putString("body", body)
                .apply()

            val cal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (forceTomorrow || timeInMillis <= System.currentTimeMillis()) {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
            }

            val intent = Intent(context, AstralithReminderReceiver::class.java).apply {
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
                putExtra(EXTRA_RESCHEDULE, true)
            }
            val pending = PendingIntent.getBroadcast(
                context,
                REQUEST_DAILY_ALARM,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
            }
        }

        fun cancelDaily(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean("enabled", false).apply()

            val intent = Intent(context, AstralithReminderReceiver::class.java)
            val pending = PendingIntent.getBroadcast(
                context,
                REQUEST_DAILY_ALARM,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            alarmManager.cancel(pending)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val title = intent.getStringExtra(EXTRA_TITLE)
            ?: prefs.getString("title", "Astralith")
            ?: "Astralith"
        val body = intent.getStringExtra(EXTRA_BODY)
            ?: prefs.getString("body", "Sudah catat pengeluaran hari ini?")
            ?: "Sudah catat pengeluaran hari ini?"

        showNotification(context, title, body)

        if (intent.getBooleanExtra(EXTRA_RESCHEDULE, false) && prefs.getBoolean("enabled", false)) {
            val hour = prefs.getInt("hour", 20)
            val minute = prefs.getInt("minute", 0)
            scheduleNextDaily(context, hour, minute, title, body, forceTomorrow = true)
        }
    }
}
