package com.astralith.astralith

import android.accounts.AccountManager
import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity is required by local_auth for BiometricPrompt on Android
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val GOOGLE_ACCOUNT_CHANNEL = "com.astralith/google_account"
        private const val REQUEST_PICK_GOOGLE_ACCOUNT = 9401
    }

    private var pendingAccountResult: MethodChannel.Result? = null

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
        }
    }
}
