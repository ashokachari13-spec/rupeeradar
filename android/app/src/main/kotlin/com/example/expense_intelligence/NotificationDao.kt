package com.example.expense_intelligence

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.Query

@Dao
interface NotificationDao {
    @Insert
    suspend fun insert(entity: NotificationEntity): Long

    @Query(
        """
        SELECT COUNT(*) > 0 FROM notification_queue
        WHERE fingerprint = :fingerprint
          AND createdAt >= :sinceMs
        """,
    )
    suspend fun existsRecentFingerprint(fingerprint: String, sinceMs: Long): Boolean

    @Query(
        """
        SELECT * FROM notification_queue
        WHERE processed = 0
        ORDER BY postTime ASC, id ASC
        LIMIT :limit
        """,
    )
    suspend fun getPending(limit: Int = 500): List<NotificationEntity>

    @Query(
        """
        UPDATE notification_queue
        SET processed = 1, processingStatus = :status
        WHERE id IN (:ids)
        """,
    )
    suspend fun markProcessed(ids: List<Long>, status: String)

    @Query(
        """
        DELETE FROM notification_queue
        WHERE processed = 1 AND createdAt < :beforeMs
        """,
    )
    suspend fun pruneProcessed(beforeMs: Long)
}
