package com.example.expense_intelligence

import android.content.Context
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

class NotificationQueueRepository private constructor(context: Context) {
    private val dao = NotificationDatabase.get(context).notificationDao()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    fun enqueue(
        packageName: String,
        title: String,
        text: String,
        bigText: String,
        postTime: Long,
        onInserted: (NotificationEntity?) -> Unit,
    ) {
        scope.launch {
            val now = System.currentTimeMillis()
            val fingerprint = NotificationFingerprint.compute(packageName, text, postTime)
            val sinceMs = now - DUPLICATE_WINDOW_MS

            if (dao.existsRecentFingerprint(fingerprint, sinceMs)) {
                onInserted(null)
                return@launch
            }

            dao.pruneProcessed(now - PRUNE_AGE_MS)

            val entity = NotificationEntity(
                packageName = packageName,
                title = title,
                text = text,
                bigText = bigText,
                postTime = postTime,
                createdAt = now,
                fingerprint = fingerprint,
            )

            val id = dao.insert(entity)
            onInserted(entity.copy(id = id))
        }
    }

    suspend fun getPending(): List<NotificationEntity> = dao.getPending()

    suspend fun markProcessed(ids: List<Long>, status: String) {
        if (ids.isEmpty()) return
        dao.markProcessed(ids, status)
    }

    fun toPayload(entity: NotificationEntity): Map<String, Any> {
        return mapOf(
            "queueId" to entity.id,
            "title" to entity.title,
            "text" to entity.text,
            "bigText" to entity.bigText,
            "packageName" to entity.packageName,
            "postTime" to entity.postTime,
            "fingerprint" to entity.fingerprint,
        )
    }

    companion object {
        private const val DUPLICATE_WINDOW_MS = 180_000L
        private const val PRUNE_AGE_MS = 7L * 24 * 60 * 60 * 1000

        @Volatile
        private var instance: NotificationQueueRepository? = null

        fun get(context: Context): NotificationQueueRepository {
            return instance ?: synchronized(this) {
                instance ?: NotificationQueueRepository(context.applicationContext)
                    .also { instance = it }
            }
        }
    }
}
