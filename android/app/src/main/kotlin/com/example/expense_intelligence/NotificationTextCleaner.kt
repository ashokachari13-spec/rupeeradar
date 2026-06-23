package com.example.expense_intelligence

import java.util.regex.Pattern

object NotificationTextCleaner {
    private val CONVERSATION_PACKAGES = setOf(
        "com.phonepe.app",
        "com.google.android.apps.nbu.paisa.user",
        "net.one97.paytm",
        "in.org.npci.upiapp",
    )

    private val MESSAGING_PACKAGES = setOf(
        "com.google.android.apps.messaging",
        "com.samsung.android.messaging",
    )

    private val AMOUNT_PATTERN = Pattern.compile(
        "(?:₹|rs\\.?|inr)\\s*[\\d,]+(?:\\.\\d{1,2})?|[\\d,]+(?:\\.\\d{1,2})?\\s*(?:/\\-|₹|rs\\.?|inr)",
        Pattern.CASE_INSENSITIVE,
    )

    private val FINANCIAL_KEYWORDS = listOf(
        "debited", "credited", "paid", "sent", "received", "upi", "utr",
        "to you", "from", "₹", "rs.", "inr", "/-",
    )

    private val GENERIC_FOOTER_MARKERS = listOf(
        "sent using",
        "paid using",
        "sent via",
        "paid via",
        "via google pay",
        "via paytm",
        "via phonepe",
        "using paytm upi",
        "using google pay",
        "using phonepe",
        "powered by upi",
    )

    data class CleanResult(
        val title: String,
        val text: String,
    )

    fun clean(
        packageName: String,
        title: String,
        text: String,
        bigText: String,
        textLines: List<String>,
        messagingTexts: List<String>,
    ): CleanResult {
        val cleanedTitle = title.trim()

        if (MESSAGING_PACKAGES.contains(packageName)) {
            val body = pickBody(text, bigText)
            return CleanResult(title = cleanedTitle, text = dedupeSentences(body))
        }

        if (textLines.isNotEmpty() && isConversationStyle(packageName, textLines)) {
            val latest = textLines.last().trim()
            return CleanResult(title = "", text = dedupeSentences(latest))
        }

        if (messagingTexts.isNotEmpty() && CONVERSATION_PACKAGES.contains(packageName)) {
            val latest = messagingTexts.last().trim()
            return CleanResult(title = "", text = dedupeSentences(latest))
        }

        val body = pickBody(text, bigText)
        val paymentText = resolvePaymentText(cleanedTitle, body)

        return CleanResult(
            title = "",
            text = dedupeSentences(paymentText),
        )
    }

    private fun resolvePaymentText(title: String, body: String): String {
        return when {
            body.isBlank() && title.isNotBlank() -> title
            title.isNotBlank() && body.isNotBlank() && isGenericFooter(body) && hasFinancialContent(title) ->
                "$title $body".trim()
            body.isNotBlank() -> body
            else -> title
        }
    }

    private fun pickBody(text: String, bigText: String): String {
        return when {
            text.isNotBlank() -> text.trim()
            bigText.isNotBlank() -> bigText.trim()
            else -> ""
        }
    }

    private fun isConversationStyle(packageName: String, textLines: List<String>): Boolean {
        return CONVERSATION_PACKAGES.contains(packageName) || textLines.size > 1
    }

    private fun isGenericFooter(text: String): Boolean {
        val lower = text.lowercase().trim()
        if (lower.isEmpty()) return false
        if (hasFinancialContent(text) && !GENERIC_FOOTER_MARKERS.any { lower.contains(it) }) {
            return false
        }
        if (GENERIC_FOOTER_MARKERS.any { lower.contains(it) }) return true
        return lower.length <= 48 && !AMOUNT_PATTERN.matcher(text).find()
    }

    private fun hasFinancialContent(text: String): Boolean {
        if (AMOUNT_PATTERN.matcher(text).find()) return true
        val lower = text.lowercase()
        return FINANCIAL_KEYWORDS.any { lower.contains(it) }
    }

    private fun dedupeSentences(raw: String): String {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return trimmed

        val parts = trimmed
            .split(Regex("[\\n]+"))
            .map { it.trim().trimEnd('.') }
            .filter { it.isNotEmpty() }

        if (parts.isEmpty()) return trimmed

        val lastIndex = parts.lastIndex

        for (i in lastIndex downTo 0) {
            val part = parts[i]
            if (part.length >= 8) {
                return part
            }
        }

        val unique = linkedSetOf<String>()
        for (part in parts) {
            unique.add(part)
        }
        return unique.lastOrNull() ?: trimmed
    }
}
