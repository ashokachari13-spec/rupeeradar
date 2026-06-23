package com.example.expense_intelligence

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "notification_queue")
data class NotificationEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val packageName: String,
    val title: String,
    val text: String,
    val bigText: String,
    val postTime: Long,
    val createdAt: Long,
    val fingerprint: String,
    val processed: Boolean = false,
    val processingStatus: String = STATUS_PENDING,
) {
    companion object {
        const val STATUS_PENDING = "pending"
        const val STATUS_PROCESSED = "processed"
        const val STATUS_REJECTED = "rejected"
        const val STATUS_DUPLICATE = "duplicate"
    }
}
