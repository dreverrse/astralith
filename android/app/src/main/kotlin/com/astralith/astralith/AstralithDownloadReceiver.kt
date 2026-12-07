package com.astralith.astralith

import android.app.DownloadManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.FileProvider
import java.io.File

/**
 * Receives Android's system DOWNLOAD_COMPLETE broadcast even when the screen is off
 * or Astralith is in the background, and posts a 1-tap Install notification.
 */
class AstralithDownloadReceiver : BroadcastReceiver() {
    companion object {
        const val UPDATER_PREFS = "astralith_updater_prefs"
        const val KEY_DOWNLOAD_ID = "active_download_id"
        const val KEY_FILE_PATH = "active_file_path"
        const val KEY_VERSION = "active_version"
        const val KEY_LANG = "active_lang"
        const val READY_NOTIFICATION_ID = 9510
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != DownloadManager.ACTION_DOWNLOAD_COMPLETE) return
        val completedId = intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1L)
        if (completedId == -1L) return

        val prefs = context.getSharedPreferences(UPDATER_PREFS, Context.MODE_PRIVATE)
        val expectedId = prefs.getLong(KEY_DOWNLOAD_ID, -1L)
        if (completedId != expectedId) return

        val filePath = prefs.getString(KEY_FILE_PATH, null) ?: return
        val version = prefs.getString(KEY_VERSION, "") ?: ""
        val lang = prefs.getString(KEY_LANG, "id") ?: "id"
        val isId = lang.lowercase() != "en"

        val dm = context.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
        val query = DownloadManager.Query().setFilterById(completedId)
        var succeeded = false
        dm.query(query)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val statusIdx = cursor.getColumnIndex(DownloadManager.COLUMN_STATUS)
                if (statusIdx >= 0 && cursor.getInt(statusIdx) == DownloadManager.STATUS_SUCCESSFUL) {
                    succeeded = true
                }
            }
        }

        if (!succeeded) return
        val apkFile = File(filePath)
        if (!apkFile.exists() || apkFile.length() < 100 * 1024) return

        try {
            val authority = "${context.packageName}.astralith.updater.fileprovider"
            val contentUri = FileProvider.getUriForFile(context, authority, apkFile)
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val pendingInstall = PendingIntent.getActivity(
                context,
                READY_NOTIFICATION_ID,
                installIntent,
                pendingFlags
            )

            val title = if (isId) {
                "Astralith v$version Siap Dipasang ✨"
            } else {
                "Astralith v$version Ready to Install ✨"
            }
            val body = if (isId) {
                "Unduhan pembaruan selesai di latar belakang. Ketuk untuk langsung memasang."
            } else {
                "Background download completed. Tap to install now."
            }

            AstralithReminderReceiver.showNotification(
                context = context,
                title = title,
                body = body,
                notificationId = READY_NOTIFICATION_ID,
                channelId = AstralithReminderReceiver.UPDATE_CHANNEL_ID,
                customIntent = pendingInstall
            )
        } catch (_: Exception) {
            // Fallback to opening app if FileProvider fails
            AstralithReminderReceiver.showNotification(
                context = context,
                title = if (isId) "Astralith v$version Siap Dipasang" else "Astralith v$version Ready",
                body = if (isId) "Ketuk untuk membuka Astralith dan pasang pembaruan." else "Tap to open Astralith and install update.",
                notificationId = READY_NOTIFICATION_ID,
                channelId = AstralithReminderReceiver.UPDATE_CHANNEL_ID
            )
        }
    }
}
