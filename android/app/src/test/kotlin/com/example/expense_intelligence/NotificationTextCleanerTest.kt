package com.example.expense_intelligence

import org.junit.Assert.assertEquals
import org.junit.Test

class NotificationTextCleanerTest {
    @Test
    fun conversationTextLines_usesLatestMessage() {
        val result = NotificationTextCleaner.clean(
            packageName = "com.phonepe.app",
            title = "PhonePe",
            text = "",
            bigText = "",
            textLines = listOf(
                "sent ₹2 to you.",
                "sent ₹1 to you.",
            ),
            messagingTexts = emptyList(),
        )

        assertEquals("sent ₹1 to you", result.text)
    }

    @Test
    fun messagingPackage_usesBodyOnly() {
        val result = NotificationTextCleaner.clean(
            packageName = "com.google.android.apps.messaging",
            title = "HDFC Bank",
            text = "Rs 500 debited from A/c **1234",
            bigText = "Rs 500 debited from A/c **1234",
            textLines = emptyList(),
            messagingTexts = emptyList(),
        )

        assertEquals("Rs 500 debited from A/c **1234", result.text)
    }

    @Test
    fun dedupeRemovesRepeatedSentences() {
        val result = NotificationTextCleaner.clean(
            packageName = "com.phonepe.app",
            title = "",
            text = "sent ₹1 to you.\nsent ₹2 to you.\nsent ₹1 to you.",
            bigText = "",
            textLines = emptyList(),
            messagingTexts = emptyList(),
        )

        assertEquals("sent ₹1 to you", result.text)
    }

    @Test
    fun gpayTitleWithFooter_mergesPaymentLine() {
        val result = NotificationTextCleaner.clean(
            packageName = "com.google.android.apps.nbu.paisa.user",
            title = "Mr POONDLA MURALI paid you ₹2.00",
            text = "Sent using Paytm UPI",
            bigText = "",
            textLines = emptyList(),
            messagingTexts = emptyList(),
        )

        assertEquals(
            "Mr POONDLA MURALI paid you ₹2.00 Sent using Paytm UPI",
            result.text,
        )
    }

    @Test
    fun gpayTitleOnly_usesTitleAsText() {
        val result = NotificationTextCleaner.clean(
            packageName = "com.google.android.apps.nbu.paisa.user",
            title = "Mr POONDLA MURALI paid you ₹2.00",
            text = "",
            bigText = "",
            textLines = emptyList(),
            messagingTexts = emptyList(),
        )

        assertEquals("Mr POONDLA MURALI paid you ₹2.00", result.text)
    }
}
