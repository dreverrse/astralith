package com.astralith.astralith

import android.nfc.Tag
import android.nfc.tech.IsoDep

/**
 * Native Android ISO-DEP / APDU Reader for Indonesian contactless e-Money cards:
 * - Mandiri e-Money / Indomaret / e-Toll
 * - BCA Flazz (Gen 1 & Gen 2)
 * - BRI BRIZZI
 * - BNI TapCash
 * Gracefully falls back to hardware UID identification for other NFC cards.
 */
object NfcCardReader {

    fun readTag(tag: Tag): Map<String, Any> {
        val uidHex = bytesToHex(tag.id ?: ByteArray(0))
        val isoDep = IsoDep.get(tag)
        if (isoDep == null) {
            return mapOf(
                "uid" to uidHex,
                "brand" to "Kartu NFC",
                "brandKey" to "nfc",
                "cardNumber" to formatUidAsCardNumber(uidHex),
                "balanceIdr" to -1L,
                "balanceReadable" to false
            )
        }

        try {
            isoDep.connect()
            isoDep.timeout = 2500

            // 1. Try Mandiri e-Money
            tryMandiriEmoney(isoDep, uidHex)?.let { return it }

            // 2. Try BCA Flazz (Gen 2 / Gen 1)
            tryBcaFlazz(isoDep, uidHex)?.let { return it }

            // 3. Try BNI TapCash
            tryBniTapCash(isoDep, uidHex)?.let { return it }

            // 4. Try BRI BRIZZI
            tryBriBrizzi(isoDep, uidHex)?.let { return it }
        } catch (_: Exception) {
            // Fall through to UID-only identification
        } finally {
            try {
                if (isoDep.isConnected) isoDep.close()
            } catch (_: Exception) {}
        }

        return mapOf(
            "uid" to uidHex,
            "brand" to "Kartu NFC",
            "brandKey" to "nfc",
            "cardNumber" to formatUidAsCardNumber(uidHex),
            "balanceIdr" to -1L,
            "balanceReadable" to false
        )
    }

    private fun tryMandiriEmoney(isoDep: IsoDep, uidHex: String): Map<String, Any>? {
        return try {
            val selectCmd = hexToBytes("00A40400080000000000000001")
            val selectResp = isoDep.transceive(selectCmd)
            if (!isSuccess9000(selectResp)) return null

            val balCmd = hexToBytes("00B500000A")
            val balResp = isoDep.transceive(balCmd)
            if (!isSuccess9000(balResp) || balResp.size < 6) return null

            // Little-endian 4-byte unsigned balance in Rupiah
            val balance = littleEndian4(balResp, 0)
            if (balance < 0 || balance > 50_000_000L) return null

            var cardNo = formatUidAsCardNumber(uidHex)
            try {
                val infoResp = isoDep.transceive(hexToBytes("00B300003F"))
                if (isSuccess9000(infoResp) && infoResp.size >= 8) {
                    val bcd = bytesToHex(infoResp.copyOfRange(0, 8))
                    if (bcd.all { it.isDigit() }) cardNo = format16Digits(bcd)
                }
            } catch (_: Exception) {}

            mapOf(
                "uid" to uidHex,
                "brand" to "Mandiri e-Money",
                "brandKey" to "emoney",
                "cardNumber" to cardNo,
                "balanceIdr" to balance,
                "balanceReadable" to true
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun tryBcaFlazz(isoDep: IsoDep, uidHex: String): Map<String, Any>? {
        val aids = listOf(
            "00A40400080000000000000002", // Flazz Gen 2
            "00A4040009A0000000180F000001" // Flazz Gen 1
        )
        for (aid in aids) {
            try {
                val selectResp = isoDep.transceive(hexToBytes(aid))
                if (!isSuccess9000(selectResp)) continue

                val balResp = isoDep.transceive(hexToBytes("5A00010000"))
                if (isSuccess9000(balResp) && balResp.size >= 6) {
                    val balance = bigEndian4(balResp, 0)
                    if (balance in 0L..50_000_000L) {
                        var cardNo = formatUidAsCardNumber(uidHex)
                        try {
                            val infoResp = isoDep.transceive(hexToBytes("5A00020000"))
                            if (isSuccess9000(infoResp) && infoResp.size >= 10) {
                                val bcd = bytesToHex(infoResp.copyOfRange(0, 8))
                                if (bcd.all { it.isDigit() }) cardNo = format16Digits(bcd)
                            }
                        } catch (_: Exception) {}

                        return mapOf(
                            "uid" to uidHex,
                            "brand" to "BCA Flazz",
                            "brandKey" to "flazz",
                            "cardNumber" to cardNo,
                            "balanceIdr" to balance,
                            "balanceReadable" to true
                        )
                    }
                }
            } catch (_: Exception) {
                continue
            }
        }
        return null
    }

    private fun tryBniTapCash(isoDep: IsoDep, uidHex: String): Map<String, Any>? {
        return try {
            val selectResp = isoDep.transceive(hexToBytes("00A4040008A000000341000101"))
            if (!isSuccess9000(selectResp)) return null

            val purseResp = isoDep.transceive(hexToBytes("903203000A"))
            if (!isSuccess9000(purseResp) || purseResp.size < 7) return null

            // 3-byte big-endian balance at bytes 2..4
            val balance = bigEndian3(purseResp, 2)
            if (balance < 0 || balance > 50_000_000L) return null

            var cardNo = formatUidAsCardNumber(uidHex)
            if (purseResp.size >= 18) {
                val bcd = bytesToHex(purseResp.copyOfRange(8, 16))
                if (bcd.all { it.isDigit() }) cardNo = format16Digits(bcd)
            }

            mapOf(
                "uid" to uidHex,
                "brand" to "BNI TapCash",
                "brandKey" to "tapcash",
                "cardNumber" to cardNo,
                "balanceIdr" to balance,
                "balanceReadable" to true
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun tryBriBrizzi(isoDep: IsoDep, uidHex: String): Map<String, Any>? {
        return try {
            val selectResp = isoDep.transceive(hexToBytes("905A00000301000000"))
            if (!isSuccessDesfire(selectResp)) return null

            val balResp = isoDep.transceive(hexToBytes("90BD0000070100000017000000"))
            if (!isSuccessDesfire(balResp) || balResp.size < 6) return null

            val balance = littleEndian4(balResp, 0)
            if (balance < 0 || balance > 50_000_000L) return null

            var cardNo = formatUidAsCardNumber(uidHex)
            try {
                val infoResp = isoDep.transceive(hexToBytes("90BD0000070000000017000000"))
                if (isSuccessDesfire(infoResp) && infoResp.size >= 11) {
                    val bcd = bytesToHex(infoResp.copyOfRange(3, 11))
                    if (bcd.all { it.isDigit() }) cardNo = format16Digits(bcd)
                }
            } catch (_: Exception) {}

            mapOf(
                "uid" to uidHex,
                "brand" to "BRI BRIZZI",
                "brandKey" to "brizzi",
                "cardNumber" to cardNo,
                "balanceIdr" to balance,
                "balanceReadable" to true
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun isSuccess9000(resp: ByteArray): Boolean {
        if (resp.size < 2) return false
        val sw1 = resp[resp.size - 2].toInt() and 0xFF
        val sw2 = resp[resp.size - 1].toInt() and 0xFF
        return sw1 == 0x90 && sw2 == 0x00
    }

    private fun isSuccessDesfire(resp: ByteArray): Boolean {
        if (resp.size < 2) return false
        val sw1 = resp[resp.size - 2].toInt() and 0xFF
        val sw2 = resp[resp.size - 1].toInt() and 0xFF
        return (sw1 == 0x91 && sw2 == 0x00) || (sw1 == 0x90 && sw2 == 0x00)
    }

    private fun littleEndian4(bytes: ByteArray, offset: Int): Long {
        return ((bytes[offset].toLong() and 0xFF)) or
            ((bytes[offset + 1].toLong() and 0xFF) shl 8) or
            ((bytes[offset + 2].toLong() and 0xFF) shl 16) or
            ((bytes[offset + 3].toLong() and 0xFF) shl 24)
    }

    private fun bigEndian4(bytes: ByteArray, offset: Int): Long {
        return ((bytes[offset].toLong() and 0xFF) shl 24) or
            ((bytes[offset + 1].toLong() and 0xFF) shl 16) or
            ((bytes[offset + 2].toLong() and 0xFF) shl 8) or
            ((bytes[offset + 3].toLong() and 0xFF))
    }

    private fun bigEndian3(bytes: ByteArray, offset: Int): Long {
        return ((bytes[offset].toLong() and 0xFF) shl 16) or
            ((bytes[offset + 1].toLong() and 0xFF) shl 8) or
            ((bytes[offset + 2].toLong() and 0xFF))
    }

    private fun hexToBytes(hex: String): ByteArray {
        val len = hex.length
        val out = ByteArray(len / 2)
        var i = 0
        while (i < len) {
            out[i / 2] = ((Character.digit(hex[i], 16) shl 4) + Character.digit(hex[i + 1], 16)).toByte()
            i += 2
        }
        return out
    }

    private fun bytesToHex(bytes: ByteArray): String {
        val sb = StringBuilder(bytes.size * 2)
        for (b in bytes) {
            sb.append(String.format("%02X", b))
        }
        return sb.toString()
    }

    private fun format16Digits(raw: String): String {
        return raw.chunked(4).joinToString(" ")
    }

    private fun formatUidAsCardNumber(uidHex: String): String {
        return if (uidHex.isEmpty()) "NFC CARD" else uidHex.chunked(4).joinToString(" ")
    }
}
