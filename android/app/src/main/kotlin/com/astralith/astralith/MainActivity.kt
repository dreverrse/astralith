package com.astralith.astralith

import android.Manifest
import android.accounts.AccountManager
import android.app.Activity
import android.app.DownloadManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.nfc.NfcAdapter
import android.os.Build
import android.os.Debug
import android.os.Environment
import android.provider.ContactsContract
import android.provider.OpenableColumns
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

// FlutterFragmentActivity is required by local_auth for BiometricPrompt on Android
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val GOOGLE_ACCOUNT_CHANNEL = "com.astralith/google_account"
        private const val FILE_PICKER_CHANNEL = "com.astralith/file_picker"
        private const val APP_UPDATER_CHANNEL = "com.astralith/app_updater"
        private const val REMINDERS_CHANNEL = "com.astralith/reminders"
        private const val SECURITY_CHANNEL = "com.astralith/security"
        private const val NFC_CHANNEL = "com.astralith/nfc"
        private const val NFC_EVENTS_CHANNEL = "com.astralith/nfc_events"
        private const val AUTO_TRACK_CHANNEL = "com.astralith/auto_track"
        private const val AUTO_TRACK_EVENTS_CHANNEL = "com.astralith/auto_track_events"
        private const val CONTACTS_CHANNEL = "com.astralith/contacts"
        private const val REQUEST_PICK_GOOGLE_ACCOUNT = 9401
        private const val REQUEST_PICK_JSON_FILE = 9402
        private const val REQUEST_POST_NOTIFICATIONS = 9403
        private const val REQUEST_READ_CONTACTS = 9404
    }

    private var pendingAccountResult: MethodChannel.Result? = null
    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingContactsPermResult: MethodChannel.Result? = null
    private var nfcAdapter: NfcAdapter? = null
    private var nfcEventSink: EventChannel.EventSink? = null
    private var nfcListeningEnabled: Boolean = false
    private var autoTrackEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GOOGLE_ACCOUNT_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickGoogleAccount" -> {
                    if (pendingAccountResult != null) {
                        result.success(mapOf("status" to "cancelled"))
                        return@setMethodCallHandler
                    }
                    try {
                        @Suppress("DEPRECATION")
                        val intent = AccountManager.newChooseAccountIntent(
                            null,
                            null,
                            arrayOf("com.google"),
                            null,
                            null,
                            null,
                            null
                        )
                        pendingAccountResult = result
                        startActivityForResult(intent, REQUEST_PICK_GOOGLE_ACCOUNT)
                    } catch (e: Exception) {
                        pendingAccountResult = null
                        result.success(
                            mapOf(
                                "status" to "unavailable",
                                "message" to (e.message ?: "Account picker unavailable")
                            )
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FILE_PICKER_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickJsonFile" -> {
                    if (pendingFileResult != null) {
                        result.success(mapOf("status" to "cancelled"))
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf(
                                    "application/json",
                                    "text/plain",
                                    "application/octet-stream",
                                    "*/*"
                                )
                            )
                        }
                        pendingFileResult = result
                        startActivityForResult(intent, REQUEST_PICK_JSON_FILE)
                    } catch (e: Exception) {
                        pendingFileResult = null
                        result.success(
                            mapOf(
                                "status" to "error",
                                "message" to (e.message ?: "File picker unavailable")
                            )
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            APP_UPDATER_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppVersion" -> {
                    try {
                        @Suppress("DEPRECATION")
                        val info = packageManager.getPackageInfo(packageName, 0)
                        val versionName = info.versionName ?: "1.0.0"
                        val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            info.longVersionCode
                        } else {
                            @Suppress("DEPRECATION")
                            info.versionCode.toLong()
                        }
                        result.success(
                            mapOf(
                                "version" to versionName,
                                "buildNumber" to buildNumber
                            )
                        )
                    } catch (e: Exception) {
                        result.success(
                            mapOf(
                                "version" to "1.16.0",
                                "buildNumber" to 22L
                            )
                        )
                    }
                }
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrBlank()) {
                        result.success(mapOf("status" to "error", "message" to "Missing APK path"))
                        return@setMethodCallHandler
                    }
                    val apkFile = File(filePath)
                    if (!apkFile.exists()) {
                        result.success(mapOf("status" to "error", "message" to "APK file not found"))
                        return@setMethodCallHandler
                    }
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val permIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(permIntent)
                            result.success(mapOf("status" to "permission_required"))
                            return@setMethodCallHandler
                        }

                        val authority = "$packageName.astralith.updater.fileprovider"
                        val contentUri = FileProvider.getUriForFile(this, authority, apkFile)
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(contentUri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success(mapOf("status" to "launched"))
                    } catch (e: Exception) {
                        result.success(
                            mapOf(
                                "status" to "error",
                                "message" to (e.message ?: "Unable to launch APK installer")
                            )
                        )
                    }
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    try {
                        val parsedUri = Uri.parse(url)
                        val intent = if (url.startsWith("mailto:", ignoreCase = true)) {
                            Intent(Intent.ACTION_SENDTO, parsedUri).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        } else {
                            Intent(Intent.ACTION_VIEW, parsedUri).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        try {
                            val fallbackIntent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(fallbackIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                "startBackgroundDownload" -> {
                    val url = call.argument<String>("url")
                    val version = call.argument<String>("version") ?: "latest"
                    val title = call.argument<String>("title") ?: "Astralith v$version"
                    val description = call.argument<String>("description")
                        ?: "Mengunduh pembaruan di latar belakang..."
                    val lang = call.argument<String>("lang") ?: "id"

                    if (url.isNullOrBlank()) {
                        result.success(mapOf("status" to "error", "message" to "Missing download URL"))
                        return@setMethodCallHandler
                    }
                    if (!isTrustedApkUrl(url)) {
                        result.success(mapOf("status" to "error", "message" to "Untrusted APK download host blocked"))
                        return@setMethodCallHandler
                    }
                    try {
                        val downloadsDir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
                        if (downloadsDir == null) {
                            result.success(mapOf("status" to "error", "message" to "External storage unavailable"))
                            return@setMethodCallHandler
                        }
                        if (!downloadsDir.exists()) downloadsDir.mkdirs()

                        // Clean previous cached Astralith APKs
                        downloadsDir.listFiles()?.forEach { f ->
                            if (f.isFile && f.name.endsWith(".apk")) {
                                try { f.delete() } catch (_: Exception) {}
                            }
                        }

                        val safeVer = version.replace(Regex("[^0-9A-Za-z._-]"), "_")
                        val fileName = "astralith-v$safeVer.apk"
                        val targetFile = File(downloadsDir, fileName)

                        val dm = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
                        val request = DownloadManager.Request(Uri.parse(url)).apply {
                            setTitle(title)
                            setDescription(description)
                            setMimeType("application/vnd.android.package-archive")
                            setNotificationVisibility(
                                DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED
                            )
                            setAllowedOverMetered(true)
                            setAllowedOverRoaming(true)
                            setDestinationInExternalFilesDir(
                                this@MainActivity,
                                Environment.DIRECTORY_DOWNLOADS,
                                fileName
                            )
                            addRequestHeader("User-Agent", "Astralith-App-Updater")
                        }
                        val downloadId = dm.enqueue(request)

                        getSharedPreferences(AstralithDownloadReceiver.UPDATER_PREFS, Context.MODE_PRIVATE)
                            .edit()
                            .putLong(AstralithDownloadReceiver.KEY_DOWNLOAD_ID, downloadId)
                            .putString(AstralithDownloadReceiver.KEY_FILE_PATH, targetFile.absolutePath)
                            .putString(AstralithDownloadReceiver.KEY_VERSION, version)
                            .putString(AstralithDownloadReceiver.KEY_LANG, lang)
                            .apply()

                        result.success(
                            mapOf(
                                "status" to "enqueued",
                                "downloadId" to downloadId,
                                "filePath" to targetFile.absolutePath
                            )
                        )
                    } catch (e: Exception) {
                        result.success(
                            mapOf(
                                "status" to "error",
                                "message" to (e.message ?: "Failed to start background download")
                            )
                        )
                    }
                }
                "queryBackgroundDownload" -> {
                    val downloadId = (call.argument<Number>("downloadId"))?.toLong() ?: -1L
                    if (downloadId <= 0L) {
                        result.success(mapOf("status" to "none"))
                        return@setMethodCallHandler
                    }
                    result.success(queryDownloadState(downloadId))
                }
                "getActiveDownload" -> {
                    val prefs = getSharedPreferences(
                        AstralithDownloadReceiver.UPDATER_PREFS,
                        Context.MODE_PRIVATE
                    )
                    val id = prefs.getLong(AstralithDownloadReceiver.KEY_DOWNLOAD_ID, -1L)
                    if (id <= 0L) {
                        result.success(mapOf("status" to "none"))
                        return@setMethodCallHandler
                    }
                    val stateMap = queryDownloadState(id).toMutableMap()
                    stateMap["downloadId"] = id
                    stateMap["version"] = prefs.getString(AstralithDownloadReceiver.KEY_VERSION, "") ?: ""
                    result.success(stateMap)
                }
                "installDownloadById" -> {
                    val downloadId = (call.argument<Number>("downloadId"))?.toLong() ?: -1L
                    val fallbackPath = call.argument<String>("filePath")
                    if (downloadId <= 0L) {
                        result.success(mapOf("status" to "error", "message" to "Invalid download ID"))
                        return@setMethodCallHandler
                    }
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val permIntent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(permIntent)
                            result.success(mapOf("status" to "permission_required"))
                            return@setMethodCallHandler
                        }

                        val contentUri = AstralithDownloadReceiver.resolveInstallUri(
                            this,
                            downloadId,
                            fallbackPath
                        )
                        if (contentUri == null) {
                            result.success(
                                mapOf(
                                    "status" to "error",
                                    "message" to "Could not locate downloaded APK file."
                                )
                            )
                            return@setMethodCallHandler
                        }

                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(contentUri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success(mapOf("status" to "launched"))
                    } catch (e: Exception) {
                        result.success(
                            mapOf(
                                "status" to "error",
                                "message" to (e.message ?: "Unable to launch APK installer")
                            )
                        )
                    }
                }
                "clearActiveDownload" -> {
                    getSharedPreferences(
                        AstralithDownloadReceiver.UPDATER_PREFS,
                        Context.MODE_PRIVATE
                    ).edit().clear().apply()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            REMINDERS_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val granted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS
                        ) == PackageManager.PERMISSION_GRANTED
                        if (!granted) {
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_POST_NOTIFICATIONS
                            )
                        }
                        result.success(granted)
                    } else {
                        result.success(true)
                    }
                }
                "scheduleDailyReminder" -> {
                    val hour = call.argument<Int>("hour") ?: 20
                    val minute = call.argument<Int>("minute") ?: 0
                    val title = call.argument<String>("title") ?: "Astralith"
                    val body = call.argument<String>("body") ?: "Sudah catat pengeluaran hari ini?"
                    val lang = call.argument<String>("lang") ?: "id"
                    AstralithReminderReceiver.scheduleNextDaily(
                        this,
                        hour,
                        minute,
                        title,
                        body,
                        lang = lang
                    )
                    result.success(true)
                }
                "cancelDailyReminder" -> {
                    AstralithReminderReceiver.cancelDaily(this)
                    result.success(true)
                }
                "showTestNotification" -> {
                    val title = call.argument<String>("title") ?: "Astralith"
                    val body = call.argument<String>("body") ?: "Smart Reminders aktif!"
                    AstralithReminderReceiver.showNotification(this, title, body)
                    result.success(true)
                }
                "showSmartNotification" -> {
                    val title = call.argument<String>("title") ?: "Astralith"
                    val body = call.argument<String>("body") ?: ""
                    val notifId = call.argument<Int>("notificationId")
                        ?: AstralithReminderReceiver.NOTIFICATION_ID
                    AstralithReminderReceiver.showNotification(
                        this,
                        title,
                        body,
                        notificationId = notifId
                    )
                    result.success(true)
                }
                "showUpdateNotification" -> {
                    val title = call.argument<String>("title") ?: "Pembaruan Astralith Tersedia"
                    val body = call.argument<String>("body") ?: "Ketuk untuk memperbarui Astralith ke versi terbaru."
                    AstralithReminderReceiver.showNotification(
                        this,
                        title,
                        body,
                        AstralithReminderReceiver.UPDATE_NOTIFICATION_ID,
                        AstralithReminderReceiver.UPDATE_CHANNEL_ID
                    )
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // Enterprise Security Channel: FLAG_SECURE & Device Integrity Diagnostics
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SECURITY_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setScreenSecure" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(true)
                }
                "checkDeviceIntegrity" -> {
                    val isDebugger = Debug.isDebuggerConnected() || Debug.waitingForDebugger()
                    val isTestKeys = (Build.TAGS ?: "").contains("test-keys")
                    val suPaths = listOf(
                        "/system/bin/su",
                        "/system/xbin/su",
                        "/sbin/su",
                        "/system/app/Superuser.apk",
                        "/data/local/bin/su",
                        "/data/local/xbin/su",
                        "/sbin/.magisk"
                    )
                    val isRooted = suPaths.any { File(it).exists() }
                    result.success(
                        mapOf(
                            "isSecure" to (!isDebugger && !isRooted),
                            "isRooted" to isRooted,
                            "isDebuggerAttached" to isDebugger,
                            "isTestKeys" to isTestKeys
                        )
                    )
                }
                else -> result.notImplemented()
            }
        }

        // Native Android NFC Reader Channel for Glass Wallet (e-Money, Flazz, BRIZZI, TapCash)
        nfcAdapter = NfcAdapter.getDefaultAdapter(this)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NFC_EVENTS_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                nfcEventSink = events
                nfcListeningEnabled = true
                enableNfcReaderMode()
            }

            override fun onCancel(arguments: Any?) {
                nfcEventSink = null
                nfcListeningEnabled = false
                disableNfcReaderMode()
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NFC_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isNfcAvailable" -> result.success(nfcAdapter != null)
                "isNfcEnabled" -> result.success(nfcAdapter?.isEnabled == true)
                "openNfcSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_NFC_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "startListening" -> {
                    nfcListeningEnabled = true
                    enableNfcReaderMode()
                    result.success(nfcAdapter?.isEnabled == true)
                }
                "stopListening" -> {
                    nfcListeningEnabled = false
                    disableNfcReaderMode()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // ==================== AUTO-TRACK FINANCIAL NOTIFICATIONS ====================
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AUTO_TRACK_EVENTS_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                autoTrackEventSink = events
                AstralithNotificationListener.liveCallback = { payload ->
                    runOnUiThread {
                        autoTrackEventSink?.success(payload)
                    }
                }
            }

            override fun onCancel(arguments: Any?) {
                autoTrackEventSink = null
                AstralithNotificationListener.liveCallback = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AUTO_TRACK_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isPermissionGranted" -> {
                    val granted = isNotificationListenerEnabled()
                    if (granted) {
                        requestNotificationListenerRebind()
                    }
                    result.success(granted)
                }
                "openPermissionSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "setConfig" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val trackBanks = call.argument<Boolean>("trackBanks") ?: true
                    val trackEWallets = call.argument<Boolean>("trackEWallets") ?: true
                    val trackInvestments = call.argument<Boolean>("trackInvestments") ?: true
                    val trackAllApps = call.argument<Boolean>("trackAllApps") ?: true
                    getSharedPreferences(
                        AstralithNotificationListener.PREFS_NAME,
                        Context.MODE_PRIVATE
                    ).edit()
                        .putBoolean(AstralithNotificationListener.KEY_ENABLED, enabled)
                        .putBoolean(AstralithNotificationListener.KEY_TRACK_BANKS, trackBanks)
                        .putBoolean(AstralithNotificationListener.KEY_TRACK_EWALLETS, trackEWallets)
                        .putBoolean(AstralithNotificationListener.KEY_TRACK_INVEST, trackInvestments)
                        .putBoolean(AstralithNotificationListener.KEY_TRACK_ALL, trackAllApps)
                        .apply()
                    if (enabled) {
                        requestNotificationListenerRebind()
                    }
                    result.success(true)
                }
                "getPendingQueue" -> {
                    result.success(AstralithNotificationListener.drainPendingQueue(this))
                }
                "clearPendingQueue" -> {
                    AstralithNotificationListener.clearPendingQueue(this)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        // ==================== OPT-IN PHONE CONTACTS SYNC ====================
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CONTACTS_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.READ_CONTACTS
                    ) == PackageManager.PERMISSION_GRANTED
                    result.success(granted)
                }
                "requestPermission" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.READ_CONTACTS
                    ) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    if (pendingContactsPermResult != null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    pendingContactsPermResult = result
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.READ_CONTACTS),
                        REQUEST_READ_CONTACTS
                    )
                }
                "openAppSettings" -> {
                    try {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "getContacts" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.READ_CONTACTS
                    ) == PackageManager.PERMISSION_GRANTED
                    if (!granted) {
                        result.success(emptyList<Map<String, String>>())
                        return@setMethodCallHandler
                    }
                    Thread {
                        val contacts = readPhoneContacts()
                        runOnUiThread {
                            result.success(contacts)
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun readPhoneContacts(): List<Map<String, String>> {
        val output = ArrayList<Map<String, String>>()
        val seenKeys = HashSet<String>()
        val projection = arrayOf(
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER
        )
        try {
            contentResolver.query(
                ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                projection,
                null,
                null,
                ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME + " ASC"
            )?.use { cursor ->
                val nameCol = cursor.getColumnIndex(
                    ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME
                )
                val phoneCol = cursor.getColumnIndex(
                    ContactsContract.CommonDataKinds.Phone.NUMBER
                )
                while (cursor.moveToNext() && output.size < 500) {
                    val rawName = if (nameCol >= 0) cursor.getString(nameCol) else null
                    val rawPhone = if (phoneCol >= 0) cursor.getString(phoneCol) else null
                    val name = rawName?.trim() ?: ""
                    val phone = rawPhone?.trim() ?: ""
                    if (name.isEmpty() || phone.isEmpty()) continue
                    val digitsOnly = phone.replace(Regex("[^0-9]"), "")
                    if (digitsOnly.length < 4) continue
                    val dedupeKey = "${name.lowercase()}_${digitsOnly.takeLast(8)}"
                    if (!seenKeys.add(dedupeKey)) continue
                    val lastFour = digitsOnly.takeLast(4)
                    output.add(
                        mapOf(
                            "name" to name,
                            "phone" to phone,
                            "lastFour" to lastFour
                        )
                    )
                }
            }
        } catch (_: Exception) {
            // Return whatever valid contacts were read so far
        }
        return output
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_READ_CONTACTS) {
            val callback = pendingContactsPermResult
            pendingContactsPermResult = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            callback?.success(granted)
        }
    }

    private fun isNotificationListenerEnabled(): Boolean {
        return try {
            val enabledListeners = Settings.Secure.getString(
                contentResolver,
                "enabled_notification_listeners"
            ) ?: return false
            val target = "$packageName/${AstralithNotificationListener::class.java.name}"
            val shortTarget = "$packageName/.AstralithNotificationListener"
            enabledListeners.split(":").any {
                it.equals(target, ignoreCase = true) ||
                    it.equals(shortTarget, ignoreCase = true) ||
                    it.contains(packageName, ignoreCase = true)
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun requestNotificationListenerRebind() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && isNotificationListenerEnabled()) {
            try {
                NotificationListenerService.requestRebind(
                    ComponentName(this, AstralithNotificationListener::class.java)
                )
            } catch (_: Exception) {
                // Non-fatal
            }
        }
    }

    override fun onResume() {
        super.onResume()
        requestNotificationListenerRebind()
        if (nfcListeningEnabled) {
            enableNfcReaderMode()
        }
    }

    override fun onPause() {
        disableNfcReaderMode()
        super.onPause()
    }

    private fun enableNfcReaderMode() {
        val adapter = nfcAdapter ?: return
        if (!adapter.isEnabled) return
        try {
            val flags = NfcAdapter.FLAG_READER_NFC_A or
                NfcAdapter.FLAG_READER_NFC_B or
                NfcAdapter.FLAG_READER_NFC_F or
                NfcAdapter.FLAG_READER_NFC_V or
                NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK
            adapter.enableReaderMode(this, { tag ->
                val payload = NfcCardReader.readTag(tag)
                runOnUiThread {
                    nfcEventSink?.success(payload)
                }
            }, flags, null)
        } catch (_: Exception) {}
    }

    private fun disableNfcReaderMode() {
        try {
            nfcAdapter?.disableReaderMode(this)
        } catch (_: Exception) {}
    }

    private fun isTrustedApkUrl(rawUrl: String): Boolean {
        val parsed = Uri.parse(rawUrl.trim())
        if (!"https".equals(parsed.scheme, ignoreCase = true)) return false
        val host = (parsed.host ?: "").lowercase()
        if (host == "astralith-web-theta.vercel.app") return true
        if (host == "github.com" && (parsed.path ?: "").lowercase().startsWith("/dreverrse/")) {
            return true
        }
        return false
    }

    private fun queryDownloadState(downloadId: Long): Map<String, Any> {
        val prefs = getSharedPreferences(
            AstralithDownloadReceiver.UPDATER_PREFS,
            Context.MODE_PRIVATE
        )
        val filePath = prefs.getString(AstralithDownloadReceiver.KEY_FILE_PATH, "") ?: ""
        return try {
            val dm = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
            val query = DownloadManager.Query().setFilterById(downloadId)
            dm.query(query)?.use { cursor ->
                if (!cursor.moveToFirst()) {
                    return mapOf("status" to "none")
                }
                val statusCol = cursor.getColumnIndex(DownloadManager.COLUMN_STATUS)
                val dlCol = cursor.getColumnIndex(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)
                val totCol = cursor.getColumnIndex(DownloadManager.COLUMN_TOTAL_SIZE_BYTES)
                val reasonCol = cursor.getColumnIndex(DownloadManager.COLUMN_REASON)
                val localUriCol = cursor.getColumnIndex(DownloadManager.COLUMN_LOCAL_URI)

                val rawStatus = if (statusCol >= 0) cursor.getInt(statusCol) else -1
                val downloaded = if (dlCol >= 0) cursor.getLong(dlCol) else 0L
                val total = if (totCol >= 0) cursor.getLong(totCol) else -1L
                val reason = if (reasonCol >= 0) cursor.getInt(reasonCol) else 0
                val resolvedPath = if (localUriCol >= 0) {
                    val uriStr = cursor.getString(localUriCol)
                    if (!uriStr.isNullOrBlank() && uriStr.startsWith("file://")) {
                        Uri.parse(uriStr).path ?: filePath
                    } else {
                        filePath
                    }
                } else {
                    filePath
                }

                val statusStr = when (rawStatus) {
                    DownloadManager.STATUS_PENDING -> "pending"
                    DownloadManager.STATUS_RUNNING -> "running"
                    DownloadManager.STATUS_PAUSED -> "paused"
                    DownloadManager.STATUS_SUCCESSFUL -> "successful"
                    DownloadManager.STATUS_FAILED -> "failed"
                    else -> "none"
                }
                mapOf(
                    "status" to statusStr,
                    "downloadedBytes" to downloaded,
                    "totalBytes" to total,
                    "filePath" to resolvedPath,
                    "reason" to reason
                )
            } ?: mapOf("status" to "none")
        } catch (e: Exception) {
            mapOf("status" to "error", "message" to (e.message ?: "Query failed"))
        }
    }

    private fun resolveDisplayName(uri: Uri): String {
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIndex >= 0 && cursor.moveToFirst()) {
                        val name = cursor.getString(nameIndex)
                        if (!name.isNullOrBlank()) return name
                    }
                }
        } catch (_: Exception) {
            // Fallback below
        }
        return uri.lastPathSegment?.substringAfterLast('/') ?: "astralith_backup.json"
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_PICK_GOOGLE_ACCOUNT) {
            val callback = pendingAccountResult
            pendingAccountResult = null
            if (callback == null) return

            if (resultCode == Activity.RESULT_OK && data != null) {
                val email = data.getStringExtra(AccountManager.KEY_ACCOUNT_NAME)
                if (!email.isNullOrBlank()) {
                    callback.success(mapOf("status" to "ok", "email" to email))
                } else {
                    callback.success(mapOf("status" to "unavailable"))
                }
            } else {
                callback.success(mapOf("status" to "cancelled"))
            }
            return
        }

        if (requestCode == REQUEST_PICK_JSON_FILE) {
            val callback = pendingFileResult
            pendingFileResult = null
            if (callback == null) return

            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val uri = data.data!!
                try {
                    val content = contentResolver.openInputStream(uri)
                        ?.bufferedReader(Charsets.UTF_8)
                        ?.use { it.readText() }
                    if (content.isNullOrBlank()) {
                        callback.success(
                            mapOf("status" to "error", "message" to "Selected file is empty")
                        )
                    } else {
                        callback.success(
                            mapOf(
                                "status" to "ok",
                                "fileName" to resolveDisplayName(uri),
                                "content" to content
                            )
                        )
                    }
                } catch (e: Exception) {
                    callback.success(
                        mapOf(
                            "status" to "error",
                            "message" to (e.message ?: "Unable to read selected file")
                        )
                    )
                }
            } else {
                callback.success(mapOf("status" to "cancelled"))
            }
        }
    }
}
