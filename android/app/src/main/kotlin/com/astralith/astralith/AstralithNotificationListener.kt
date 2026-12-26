package com.astralith.astralith

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest

/**
 * Privacy-first Android NotificationListenerService for Astralith Auto-Track.
 *
 * - Strictly requires explicit Android Notification Access permission granted by the user
 *   AND the in-app `auto_track_enabled` toggle to be turned ON.
 * - Processes everything 100% locally on-device (never uploads raw notifications).
 * - Monitors Banks, E-Wallets, Investment/Crypto apps, and (optionally) any app
 *   whose notification contains real financial transaction text.
 * - Queues captured transaction alerts in SharedPreferences when Astralith is closed,
 *   and streams them live to MainActivity EventChannel when Astralith is open.
 */
class AstralithNotificationListener : NotificationListenerService() {

    companion object {
        const val PREFS_NAME = "astralith_auto_track_prefs"
        const val KEY_ENABLED = "auto_track_enabled"
        const val KEY_TRACK_BANKS = "track_banks"
        const val KEY_TRACK_EWALLETS = "track_ewallets"
        const val KEY_TRACK_INVEST = "track_investments"
        const val KEY_TRACK_ALL = "track_all_apps"
        const val KEY_PENDING_QUEUE = "pending_notifications_json"
        private const val KEY_DEDUP_MAP = "dedup_hashes_json"
        private const val MAX_QUEUE_SIZE = 50
        private const val DEDUP_WINDOW_MS = 120_000L

        @Volatile
        var liveCallback: ((Map<String, Any>) -> Unit)? = null

        // Curated Indonesian & Global Bank Packages
        private val BANK_PACKAGES = setOf(
            "com.bca",
            "com.bca.mybca.omni.android",
            "com.bca.mybca",
            "id.bmri.livin",
            "com.bankmandiri.mandirionline",
            "id.co.bri.brimo",
            "src.com.bni",
            "id.bni.wondr",
            "id.co.bankbkemobile.digitalbank", // SeaBank
            "com.jago.digitalBanking", // Bank Jago
            "com.bcadigital.blu", // blu by BCA Digital
            "com.bsm.activity2", // BSI Mobile
            "id.co.bsi.byond", // BYOND by BSI
            "net.myinfosys.PermataMobileX", // PermataME
            "id.co.cimbniaga.mobile.android", // OCTO Mobile
            "com.btpn.dc", // Jenius
            "com.dbs.id.digitalbank", // digibank
            "com.allobank.app", // Allo Bank
            "id.co.bankdigital.krom", // Krom Bank
            "id.superbank.app", // Superbank
            "id.co.linebank.app", // LINE Bank
            "com.danamon.dbank", // D-Bank PRO
            "com.bankmega.msmiledev", // M-Smile
            "id.co.bankmega.msmile",
            "com.bankpanin.mobile",
            "com.transferwise.android", // Wise
            "com.revolut.revolut",
            "com.paypal.android.p2pmobile"
        )

        // Curated Indonesian & Global E-Wallet Packages
        private val EWALLET_PACKAGES = setOf(
            "com.gojek.app",
            "com.gojek.gopay",
            "id.dana",
            "ovo.id",
            "com.shopee.id",
            "com.shopeepay.id",
            "com.telkom.mwallet", // LinkAja
            "com.grabtaxi.passenger", // Grab
            "id.flip", // Flip
            "com.indomaret.isaku", // i.Saku
            "id.astrapay.mobile", // AstraPay
            "com.doku.wallet", // DOKU
            "com.google.android.apps.walletnfcrel" // Google Wallet
        )

        // Curated Investment, Stocks & Crypto Packages
        private val INVESTMENT_PACKAGES = setOf(
            "com.bibit.bibitid",
            "com.stockbit.android",
            "ajaib.co.id",
            "com.ajaib.crypto",
            "com.pluang.app",
            "com.bareksa.app",
            "com.pintu.pintu",
            "id.co.bitcoin", // Indodax
            "com.tokocrypto.mobile",
            "com.binance.dev",
            "com.okinc.okex.gp",
            "com.triv.app",
            "com.nanovest.app",
            "com.indopremier.ipot",
            "com.gotrade.android",
            "com.bybit.app",
            "com.coinbase.android"
        )

        private val CURRENCY_HINT_REGEX = Regex(
            pattern = """(rp\.?\s*\d|idr\s*\d|\$\s*\d|usdt\s*\d|usd\s*\d)""",
            option = RegexOption.IGNORE_CASE
        )

        private val TX_KEYWORD_HINT_REGEX = Regex(
            pattern = """(transaksi|pembayaran|bayar|qris|transfer|kirim|terima|top\s*up|isi\s+saldo|diterima|menerima|masuk|keluar|berkurang|bertambah|berhasil|sukses|debet|debit|kredit|beli|jual|dividen|investasi|saham|reksa|crypto|kripto|paid|payment|received|sent|purchase|order\s+filled)""",
            option = RegexOption.IGNORE_CASE
        )

        private val OTP_OR_SPAM_REGEX = Regex(
            pattern = """(\botp\b|kode\s+verifikasi|verification\s+code|kode\s+rahasia|jangan\s+berikan|promo\s+spesial|diskon\s+hingga|voucher\s+gratis|flash\s+sale|klaim\s+sekarang)""",
            option = RegexOption.IGNORE_CASE
        )

        fun drainPendingQueue(context: Context): List<Map<String, Any>> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_PENDING_QUEUE, null) ?: return emptyList()
            val out = mutableListOf<Map<String, Any>>()
            try {
                val arr = JSONArray(raw)
                for (i in 0 until arr.length()) {
                    val obj = arr.optJSONObject(i) ?: continue
                    out.add(
                        mapOf(
                            "id" to obj.optString("id"),
                            "packageName" to obj.optString("packageName"),
                            "sourceCategory" to obj.optString("sourceCategory"),
                            "title" to obj.optString("title"),
                            "text" to obj.optString("text"),
                            "timestampMs" to obj.optLong("timestampMs")
                        )
                    )
                }
            } catch (_: Exception) {
                // Ignore malformed JSON
            }
            prefs.edit().remove(KEY_PENDING_QUEUE).apply()
            return out
        }

        fun clearPendingQueue(context: Context) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_PENDING_QUEUE)
                .apply()
        }
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                requestRebind(ComponentName(this, AstralithNotificationListener::class.java))
            } catch (_: Exception) {
                // Non-fatal
            }
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return

        // Never inspect Astralith's own notifications or system UI
        if (pkg == packageName || pkg == "android" || pkg == "com.android.systemui") return

        // Ignore ongoing/group summary notifications
        val notification = sbn.notification ?: return
        if ((notification.flags and Notification.FLAG_ONGOING_EVENT) != 0) return
        if ((notification.flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        // Strictly require explicit user opt-in inside Astralith
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ENABLED, false)) return

        val trackBanks = prefs.getBoolean(KEY_TRACK_BANKS, true)
        val trackEWallets = prefs.getBoolean(KEY_TRACK_EWALLETS, true)
        val trackInvest = prefs.getBoolean(KEY_TRACK_INVEST, true)
        val trackAll = prefs.getBoolean(KEY_TRACK_ALL, true)

        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
        val bodyText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: ""
        val subText = extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()?.trim() ?: ""
        val textLines = extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
            ?.mapNotNull { it?.toString()?.trim() }
            ?.filter { it.isNotEmpty() }
            ?.joinToString(" ")
            ?: ""
        val text = when {
            !bigText.isNullOrBlank() -> bigText
            bodyText.isNotBlank() -> bodyText
            textLines.isNotBlank() -> textLines
            else -> subText
        }
        val combined = "$title $text".trim()

        if (combined.length < 8) return
        if (OTP_OR_SPAM_REGEX.containsMatchIn(combined)) return

        // Determine source category & whether it matches user's enabled categories
        val sourceCategory = when {
            BANK_PACKAGES.contains(pkg) -> if (trackBanks) "bank" else return
            EWALLET_PACKAGES.contains(pkg) -> if (trackEWallets) "ewallet" else return
            INVESTMENT_PACKAGES.contains(pkg) -> if (trackInvest) "investment" else return
            else -> {
                if (!trackAll) return
                // For non-whitelisted apps, require BOTH currency amount + financial transaction verb
                if (!CURRENCY_HINT_REGEX.containsMatchIn(combined)) return
                if (!TX_KEYWORD_HINT_REGEX.containsMatchIn(combined)) return
                "other"
            }
        }

        // Even for known financial apps, require a currency/amount marker so promos are ignored
        if (!CURRENCY_HINT_REGEX.containsMatchIn(combined)) return

        val nowMs = System.currentTimeMillis()
        val hash = sha256Short("$pkg|$title|$text")
        if (isDuplicateRecently(prefs, hash, nowMs)) return

        val payload = mapOf<String, Any>(
            "id" to "ntf_${nowMs}_${hash.take(8)}",
            "packageName" to pkg,
            "sourceCategory" to sourceCategory,
            "title" to title,
            "text" to text,
            "timestampMs" to nowMs
        )

        val callback = liveCallback
        if (callback != null) {
            try {
                callback.invoke(payload)
                return
            } catch (_: Exception) {
                // Fall back to persistent queue if Flutter engine wasn't ready
            }
        }
        enqueuePersistent(prefs, payload)
    }

    private fun isDuplicateRecently(
        prefs: android.content.SharedPreferences,
        hash: String,
        nowMs: Long
    ): Boolean {
        val raw = prefs.getString(KEY_DEDUP_MAP, null)
        val obj = try {
            if (raw.isNullOrBlank()) JSONObject() else JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }

        val lastTs = obj.optLong(hash, 0L)
        if (lastTs > 0L && (nowMs - lastTs) < DEDUP_WINDOW_MS) {
            return true
        }

        // Prune expired entries & store current hash
        val next = JSONObject()
        val keys = obj.keys()
        while (keys.hasNext()) {
            val k = keys.next()
            val ts = obj.optLong(k, 0L)
            if (nowMs - ts < DEDUP_WINDOW_MS) {
                next.put(k, ts)
            }
        }
        next.put(hash, nowMs)
        prefs.edit().putString(KEY_DEDUP_MAP, next.toString()).apply()
        return false
    }

    private fun enqueuePersistent(
        prefs: android.content.SharedPreferences,
        payload: Map<String, Any>
    ) {
        val raw = prefs.getString(KEY_PENDING_QUEUE, null)
        val arr = try {
            if (raw.isNullOrBlank()) JSONArray() else JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }

        val item = JSONObject().apply {
            put("id", payload["id"])
            put("packageName", payload["packageName"])
            put("sourceCategory", payload["sourceCategory"])
            put("title", payload["title"])
            put("text", payload["text"])
            put("timestampMs", payload["timestampMs"])
        }
        arr.put(item)

        // Trim oldest entries if queue exceeds MAX_QUEUE_SIZE
        val trimmed = JSONArray()
        val start = if (arr.length() > MAX_QUEUE_SIZE) arr.length() - MAX_QUEUE_SIZE else 0
        for (i in start until arr.length()) {
            trimmed.put(arr.get(i))
        }
        prefs.edit().putString(KEY_PENDING_QUEUE, trimmed.toString()).apply()
    }

    private fun sha256Short(input: String): String {
        val md = MessageDigest.getInstance("SHA-256")
        val bytes = md.digest(input.toByteArray(Charsets.UTF_8))
        return bytes.take(8).joinToString("") { "%02x".format(it) }
    }
}
