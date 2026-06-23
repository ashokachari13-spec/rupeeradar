package com.example.expense_intelligence

import java.security.MessageDigest
import java.util.regex.Pattern

object NotificationFingerprint {
    private val AMOUNT_PATTERN = Pattern.compile(
        "(?:₹|rs\\.?|inr)\\s*([\\d,]+(?:\\.\\d{1,2})?)|([\\d,]+(?:\\.\\d{1,2})?)\\s*(?:/\\-|₹|rs\\.?|inr)",
        Pattern.CASE_INSENSITIVE,
    )

    fun compute(packageName: String, text: String, postTime: Long): String {
        val normalized = normalize(text)
        val amount = extractAmount(text)
        val minuteBucket = postTime / 60_000
        val raw = "$packageName|$normalized|$amount|$minuteBucket"
        return sha256(raw)
    }

    fun normalize(text: String): String {
        return text.lowercase()
            .replace(Regex("\\s+"), " ")
            .replace(Regex("[^a-z0-9₹/.\\- ]"), "")
            .trim()
    }

    private fun extractAmount(text: String): String {
        val matcher = AMOUNT_PATTERN.matcher(text)
        if (matcher.find()) {
            val group = matcher.group(1) ?: matcher.group(2)
            return group?.replace(",", "") ?: ""
        }
        return ""
    }

    private fun sha256(value: String): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val hash = digest.digest(value.toByteArray())
        return hash.joinToString("") { "%02x".format(it) }
    }
}
