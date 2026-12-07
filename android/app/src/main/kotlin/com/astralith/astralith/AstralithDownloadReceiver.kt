package com.astralith.astralith

import android.app.DownloadManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

/**
 * Receives Android's system DOWNLOAD_COMPLETE broadcast even when the screen is off
 * or Astralith is in the background, resolves the exact DownloadManager URI/file,
 * and posts a 1-tap Install notification.
 */
class AstralithDownloadReceiver : BroadcastReceiver() {
    companion object {
        const val UPDATER_PREFS = "astralith_updater_prefs"
        const val KEY_DOWNLOAD_ID = "active_download_id"
        const val KEY_FILE_PATH = "active_file_path"
        const val KEY_VERSION = "active_version"
        const val KEY_LANG = "active_lang"
        const val READY_NOTIFICATION_ID = 9510

        /**
         * Resolves a completed DownloadManager entry into a FileProvider-installable Uri.
         * Handles:
         * 1. Exact COLUMN_LOCAL_URI file:// path (even if Android renamed file to -1.apk or Astralith.apk)
         * 2. Saved fallback path
         * 3. Scoped-storage fallback via dm.openDownloadedFile() copied into internal cacheDir/updates/
         * 4. Direct dm.getUriForDownloadedFile() content:// URI fallback
         */
        fun resolveInstallUri(
            context: Context,
            downloadId: Long,
            fallbackFilePath: String?
        ): Uri? {
            val dm = context.getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            val authority = "${context.packageName}.astralith.updater.fileprovider"

            // 1. Check exact COLUMN_LOCAL_URI from DownloadManager cursor
            var localUriStr: String? = null
            try {
                val query = DownloadManager.Query().setFilterById(downloadId)
                dm.query(query)?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val col = cursor.getColumnIndex(DownloadManager.COLUMN_LOCAL_URI)
                        if (col >= 0) localUriStr = cursor.getString(col)
                    }
                }
            } catch (_: Exception) {}

            if (!localUriStr.isNullOrBlank()) {
                val parsed = Uri.parse(localUriStr)
                if ("file".equals(parsed.scheme, ignoreCase = true) && !parsed.path.isNullOrBlank()) {
                    val f = File(parsed.path!!)
                    if (f.exists() && f.length() > 100 * 1024) {
                        try {
                            return FileProvider.getUriForFile(context, authority, f)
                        } catch (_: Exception) {
                            // Copy to internal cache below if FileProvider path doesn't cover it
                            copyToInternalCache(context, f)?.let { cached ->
                                return FileProvider.getUriForFile(context, authority, cached)
                            }
                        }
                    }
                }
            }

            // 2. Check saved fallback path
            if (!fallbackFilePath.isNullOrBlank()) {
                val f = File(fallbackFilePath)
                if (f.exists() && f.length() > 100 * 1024) {
                    try {
                        return FileProvider.getUriForFile(context, authority, f)
                    } catch (_: Exception) {
                        copyToInternalCache(context, f)?.let { cached ->
                            return FileProvider.getUriForFile(context, authority, cached)
                        }
                    }
                }
            }

            // 3. Open via DownloadManager ParcelFileDescriptor -> copy to guaranteed internal cacheDir/updates/
            try {
                dm.openDownloadedFile(downloadId)?.use { pfd ->
                    val updatesDir = File(context.cacheDir, "updates").apply { mkdirs() }
                    val target = File(updatesDir, "astralith-install.apk")
                    FileInputStream(pfd.fileDescriptor).use { input ->
                        FileOutputStream(target).use { output ->
                            input.copyTo(output, bufferSize = 64 * 1024)
                        }
                    }
                    if (target.exists() && target.length() > 100 * 1024) {
                        return FileProvider.getUriForFile(context, authority, target)
                    }
                }
            } catch (_: Exception) {}

            // 4. Final fallback: DownloadManager's own content:// URI
            return try {
                dm.getUriForDownloadedFile(downloadId)
            } catch (_: Exception) {
                null
            }
        }

        private fun copyToInternalCache(context: Context, src: File): File? {
            return try {
                val updatesDir = File(context.cacheDir, "updates").apply { mkdirs() }
                val dst = File(updatesDir, "astralith-install.apk")
                src.inputStream().use { input ->
                    dst.outputStream().use { output ->
                        input.copyTo(output, bufferSize = 64 * 1024)
                    }
                }
                if (dst.exists() && dst.length() > 100 * 1024) dst else null
            } catch (_: Exception) {
                null
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != DownloadManager.ACTION_DOWNLOAD_COMPLETE) return
        val completedId = intent.getLongExtra(DownloadManager.EXTRA_DOWNLOAD_ID, -1L)
        if (completedId == -1L) return

        val prefs = context.getSharedPreferences(UPDATER_PREFS, Context.MODE_PRIVATE)
        val expectedId = prefs.getLong(KEY_DOWNLOAD_ID, -1L)
        if (completedId != expectedId) return

        val filePath = prefs.getString(KEY_FILE_PATH, null)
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

        try {
            val contentUri = resolveInstallUri(context, completedId, filePath)
            if (contentUri != null) {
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
                AstralithReminderReceiver.showNotification(
                    context = context,
                    title = title,
                    body = body,
                    notificationId = READY_NOTIFICATION_ID,
                    channelId = AstralithReminderReceiver.UPDATE_CHANNEL_ID,
                    customIntent = pendingInstall
                )
                return
            }
        } catch (_: Exception) {}

        // Fallback to opening app if URI creation failed
        AstralithReminderReceiver.showNotification(
            context = context,
            title = title,
            body = if (isId) "Ketuk untuk membuka Astralith dan pasang pembaruan." else "Tap to open Astralith and install update.",
            notificationId = READY_NOTIFICATION_ID,
            channelId = AstralithReminderReceiver.UPDATE_CHANNEL_ID
        )
    }
}
