package com.astralith.astralith

import android.accounts.AccountManager
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity is required by local_auth for BiometricPrompt on Android
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val GOOGLE_ACCOUNT_CHANNEL = "com.astralith/google_account"
        private const val FILE_PICKER_CHANNEL = "com.astralith/file_picker"
        private const val REQUEST_PICK_GOOGLE_ACCOUNT = 9401
        private const val REQUEST_PICK_JSON_FILE = 9402
    }

    private var pendingAccountResult: MethodChannel.Result? = null
    private var pendingFileResult: MethodChannel.Result? = null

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
