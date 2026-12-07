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
        const val CHANNEL_ID = "astralith_smart_alerts_v2"
        const val CHANNEL_NAME = "Astralith Smart Alerts"
        const val UPDATE_CHANNEL_ID = "astralith_updates_v2"
        const val UPDATE_CHANNEL_NAME = "Astralith App Updates"
        const val PREFS_NAME = "astralith_reminders_prefs"
        const val EXTRA_TITLE = "reminder_title"
        const val EXTRA_BODY = "reminder_body"
        const val EXTRA_LANG = "reminder_lang"
        const val EXTRA_RESCHEDULE = "reminder_reschedule"
        const val REQUEST_DAILY_ALARM = 9501
        const val NOTIFICATION_ID = 9502
        const val UPDATE_NOTIFICATION_ID = 9503
        const val BUDGET_NOTIFICATION_ID = 9504
        const val BILL_NOTIFICATION_ID = 9505
        const val RANK_NOTIFICATION_ID = 9506
        const val STREAK_NOTIFICATION_ID = 9507

        private val ROTATING_PROMPTS_ID = listOf(
            "Jaga Streak Kosmikmu! 🔥" to "Luangkan 10 detik untuk catat transaksi hari ini supaya streak & rank Astralith terus naik.",
            "Cek Batas Aman Harian 💡" to "Sudah cek sisa anggaran hari ini? Buka Analitik atau tanya Astra AI biar tetap aman sampai akhir bulan.",
            "Ada Struk Belanja Hari Ini? 🧾" to "Foto struk langsung di dalam Astra AI — nama toko & total belanja terisi otomatis dalam hitungan detik.",
            "Rekap Cepat Dompetmu 💳" to "Pastikan saldo GoPay, DANA, dan rekeningmu selalu sinkron dengan catatan pengeluaran hari ini.",
            "Waktunya Evaluasi Pengeluaran 📊" to "Catat jajan & kopi hari ini agar peta kalender arus kas bulanmu makin akurat.",
            "Pantau Emas, Kripto & Saham 📈" to "Harga pasar live terus bergerak! Cek portofolio & Total Kekayaan Bersihmu di Astralith sekarang.",
            "Menuju Rank Berikutnya ✨" to "Konsistensi kecil setiap hari bikin finansial makin kuat. Yuk catat transaksi terakhir hari ini!",
            "Tanya Astra AI Malam Ini 🤖" to "Bingung kondisi keuangan bulan ini? Chat Astra AI untuk ringkasan instan & saran hemat personal.",
            "Cek Tagihan & Piutang 📋" to "Jangan sampai lupa tagihan rutin atau patungan teman. Pantau semuanya rapi di satu aplikasi.",
            "Tutup Hari Dengan Catatan Rapi 🌙" to "Satu catatan singkat malam ini membantu kamu lebih tenang mengatur keuangan esok hari."
        )

        private val ROTATING_PROMPTS_EN = listOf(
            "Keep Your Cosmic Streak Alive! 🔥" to "Take 10 seconds to log today's spending and keep climbing your Astralith rank.",
            "Check Today's Safe Spend Limit 💡" to "Stay on track before month-end. Check Insights or ask Astra AI for a quick pace check.",
            "Got a Receipt Today? 🧾" to "Scan receipts right inside Astra AI — merchant and total auto-fill in seconds.",
            "Quick Wallet Check-In 💳" to "Keep your wallets and bank balances accurate by logging today's activity.",
            "Update Your Cashflow Calendar 📊" to "Logging small daily purchases keeps your monthly heatmap and health score sharp.",
            "Check Gold, Crypto & Net Worth 📈" to "Markets moved today — check your live Portfolio and Total Net Worth in Astralith.",
            "Climb to Your Next Rank ✨" to "Small daily habits build lasting wealth. Log your latest transaction now!",
            "Chat With Astra AI Tonight 🤖" to "Want an instant monthly recap or saving tip? Ask Astra AI anytime."
        )

        fun ensureChannels(context: Context) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

                val alertsChannel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Smart daily streaks, budget alerts, recurring bills & Cosmic Rank notifications"
                    enableVibration(true)
                    enableLights(true)
                }
                manager.createNotificationChannel(alertsChannel)

                val updateChannel = NotificationChannel(
                    UPDATE_CHANNEL_ID,
                    UPDATE_CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Astralith background APK updates & ready-to-install alerts"
                    enableVibration(true)
                }
                manager.createNotificationChannel(updateChannel)
            }
        }

        fun showNotification(
            context: Context,
            title: String,
            body: String,
            notificationId: Int = NOTIFICATION_ID,
            channelId: String = CHANNEL_ID,
            customIntent: PendingIntent? = null
        ) {
            ensureChannels(context)
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val contentIntent = customIntent ?: context.packageManager
                .getLaunchIntentForPackage(context.packageName)
                ?.apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                ?.let { launchIntent ->
                    PendingIntent.getActivity(context, notificationId, launchIntent, pendingFlags)
                }

            val notification = NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                .setAutoCancel(true)
                .setDefaults(NotificationCompat.DEFAULT_ALL)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .apply {
                    if (contentIntent != null) setContentIntent(contentIntent)
                }
                .build()

            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(notificationId, notification)
        }

        private fun pickNextPrompt(context: Context, lang: String): Pair<String, String> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val pool = if (lang.lowercase() == "en") ROTATING_PROMPTS_EN else ROTATING_PROMPTS_ID
            val lastIdx = prefs.getInt("last_prompt_idx", -1)
            val dayOfYear = Calendar.getInstance().get(Calendar.DAY_OF_YEAR)
            var nextIdx = (dayOfYear + (lastIdx + 1)) % pool.size
            if (nextIdx == lastIdx) {
                nextIdx = (lastIdx + 1) % pool.size
            }
            prefs.edit().putInt("last_prompt_idx", nextIdx).apply()
            return pool[nextIdx]
        }

        fun scheduleNextDaily(
            context: Context,
            hour: Int,
            minute: Int,
            title: String,
            body: String,
            lang: String = "id",
            forceTomorrow: Boolean = false
        ) {
            ensureChannels(context)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean("enabled", true)
                .putInt("hour", hour)
                .putInt("minute", minute)
                .putString("title", title)
                .putString("body", body)
                .putString("lang", lang)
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
                putExtra(EXTRA_LANG, lang)
                putExtra(EXTRA_RESCHEDULE, true)
            }
            val pending = PendingIntent.getBroadcast(
                context,
                REQUEST_DAILY_ALARM,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    if (alarmManager.canScheduleExactAlarms()) {
                        alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
                    } else {
                        alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
                    }
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
                } else {
                    alarmManager.setExact(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
                }
            } catch (_: SecurityException) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, cal.timeInMillis, pending)
                }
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

        // Automatically restore scheduled daily reminder after device reboot or app update!
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            if (prefs.getBoolean("enabled", false)) {
                val hour = prefs.getInt("hour", 20)
                val minute = prefs.getInt("minute", 0)
                val title = prefs.getString("title", "Astralith") ?: "Astralith"
                val body = prefs.getString("body", "Sudah catat pengeluaran hari ini?")
                    ?: "Sudah catat pengeluaran hari ini?"
                val lang = prefs.getString("lang", "id") ?: "id"
                scheduleNextDaily(context, hour, minute, title, body, lang = lang, forceTomorrow = false)
            }
            return
        }

        val lang = intent.getStringExtra(EXTRA_LANG)
            ?: prefs.getString("lang", "id")
            ?: "id"
        val (rotatedTitle, rotatedBody) = pickNextPrompt(context, lang)
        showNotification(context, rotatedTitle, rotatedBody, NOTIFICATION_ID, CHANNEL_ID)

        if (intent.getBooleanExtra(EXTRA_RESCHEDULE, false) && prefs.getBoolean("enabled", false)) {
            val hour = prefs.getInt("hour", 20)
            val minute = prefs.getInt("minute", 0)
            val savedTitle = prefs.getString("title", rotatedTitle) ?: rotatedTitle
            val savedBody = prefs.getString("body", rotatedBody) ?: rotatedBody
            scheduleNextDaily(
                context,
                hour,
                minute,
                savedTitle,
                savedBody,
                lang = lang,
                forceTomorrow = true
            )
        }
    }
}
