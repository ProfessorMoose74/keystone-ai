package com.keystoneai.services

import android.content.Context
import androidx.work.*
import com.keystoneai.data.api.APIService
import com.keystoneai.data.local.OfflineDatabase
import com.keystoneai.data.model.*
import com.keystoneai.utils.NetworkMonitor
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import java.util.concurrent.TimeUnit
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class SyncService @Inject constructor(
    @ApplicationContext private val context: Context,
    private val apiService: APIService,
    private val offlineDatabase: OfflineDatabase,
    private val networkMonitor: NetworkMonitor
) {

    private val _isSyncing = MutableStateFlow(false)
    val isSyncing: StateFlow<Boolean> = _isSyncing.asStateFlow()

    private val _lastSyncTime = MutableStateFlow<Long?>(null)
    val lastSyncTime: StateFlow<Long?> = _lastSyncTime.asStateFlow()

    private val _syncStatus = MutableStateFlow("Ready")
    val syncStatus: StateFlow<String> = _syncStatus.asStateFlow()

    init {
        loadLastSyncTime()
        schedulePeriodicSync()
    }

    private fun loadLastSyncTime() {
        val sharedPrefs = context.getSharedPreferences("keystone_sync", Context.MODE_PRIVATE)
        val lastSync = sharedPrefs.getLong("last_sync_time", 0L)
        _lastSyncTime.value = if (lastSync > 0) lastSync else null
    }

    private fun saveLastSyncTime(timestamp: Long) {
        _lastSyncTime.value = timestamp
        val sharedPrefs = context.getSharedPreferences("keystone_sync", Context.MODE_PRIVATE)
        sharedPrefs.edit().putLong("last_sync_time", timestamp).apply()
    }

    private fun schedulePeriodicSync() {
        val constraints = Constraints.Builder()
            .setRequiredNetworkType(NetworkType.CONNECTED)
            .setRequiresBatteryNotLow(true)
            .build()

        val syncRequest = PeriodicWorkRequestBuilder<SyncWorker>(15, TimeUnit.MINUTES)
            .setConstraints(constraints)
            .setBackoffCriteria(
                BackoffPolicy.EXPONENTIAL,
                WorkRequest.MIN_BACKOFF_MILLIS,
                TimeUnit.MILLISECONDS
            )
            .build()

        WorkManager.getInstance(context)
            .enqueueUniquePeriodicWork(
                "keystone_sync",
                ExistingPeriodicWorkPolicy.KEEP,
                syncRequest
            )
    }

    suspend fun syncIfNeeded(): Boolean {
        if (!networkMonitor.isConnected.first()) {
            return false
        }

        val lastSync = _lastSyncTime.value ?: 0L
        val currentTime = System.currentTimeMillis()
        val timeSinceLastSync = currentTime - lastSync

        // Sync if more than 5 minutes since last sync
        return if (timeSinceLastSync > 300_000) {
            performSync()
        } else {
            false
        }
    }

    suspend fun performSync(): Boolean {
        if (_isSyncing.value) return false

        _isSyncing.value = true
        _syncStatus.value = "Syncing..."

        return try {
            // Sync conversations
            syncConversations()

            // Sync pending messages
            syncPendingMessages()

            // Sync bookmarks
            syncBookmarks()

            // Update sync time
            saveLastSyncTime(System.currentTimeMillis())
            _syncStatus.value = "Synced"

            // Reset status after delay
            kotlinx.coroutines.delay(3000)
            _syncStatus.value = "Ready"

            true
        } catch (e: Exception) {
            _syncStatus.value = "Sync failed: ${e.message}"

            // Reset status after delay
            kotlinx.coroutines.delay(3000)
            _syncStatus.value = "Ready"

            false
        } finally {
            _isSyncing.value = false
        }
    }

    private suspend fun syncConversations() {
        try {
            // Get server conversations
            val response = apiService.getConversations()
            if (response.isSuccessful) {
                val serverConversations = response.body() ?: emptyList()

                // Save server conversations to local DB
                serverConversations.forEach { conversation ->
                    offlineDatabase.conversationDao().insertOrUpdate(conversation.toEntity())
                }

                // Upload local-only conversations
                val localConversations = offlineDatabase.conversationDao().getLocalOnly()
                localConversations.forEach { localConv ->
                    // TODO: Upload to server and update with server ID
                }
            }
        } catch (e: Exception) {
            throw Exception("Failed to sync conversations: ${e.message}")
        }
    }

    private suspend fun syncPendingMessages() {
        val pendingMessages = offlineDatabase.messageDao().getPendingSync()

        pendingMessages.forEach { messageEntity ->
            try {
                // TODO: Upload message to server
                // Mark as synced
                offlineDatabase.messageDao().markSynced(messageEntity.id)
            } catch (e: Exception) {
                // Log error but continue with other messages
                println("Failed to sync message ${messageEntity.id}: ${e.message}")
            }
        }
    }

    private suspend fun syncBookmarks() {
        try {
            // Get local bookmarks that need syncing
            val localBookmarks = offlineDatabase.bookmarkDao().getPendingSync()

            localBookmarks.forEach { bookmark ->
                // TODO: Upload bookmark to server
                // Mark as synced
                offlineDatabase.bookmarkDao().markSynced(bookmark.id)
            }

            // TODO: Download server bookmarks and merge
        } catch (e: Exception) {
            throw Exception("Failed to sync bookmarks: ${e.message}")
        }
    }

    fun forceSync() {
        // Trigger immediate sync via WorkManager
        val constraints = Constraints.Builder()
            .setRequiredNetworkType(NetworkType.CONNECTED)
            .build()

        val syncRequest = OneTimeWorkRequestBuilder<SyncWorker>()
            .setConstraints(constraints)
            .build()

        WorkManager.getInstance(context).enqueue(syncRequest)
    }
}

// Extension functions for model conversion
private fun Conversation.toEntity(): ConversationEntity {
    return ConversationEntity(
        id = this.id,
        title = this.title,
        createdAt = this.createdAt,
        updatedAt = this.updatedAt,
        isSynced = true
    )
}

// Worker for background sync
class SyncWorker @Inject constructor(
    context: Context,
    params: WorkerParameters,
    private val syncService: SyncService
) : CoroutineWorker(context, params) {

    override suspend fun doWork(): Result {
        return try {
            val success = syncService.performSync()
            if (success) Result.success() else Result.retry()
        } catch (e: Exception) {
            Result.retry()
        }
    }
}

// Database entities for offline storage
data class ConversationEntity(
    val id: Int,
    val title: String,
    val createdAt: java.util.Date,
    val updatedAt: java.util.Date,
    val isSynced: Boolean = false
)

data class MessageEntity(
    val id: Int,
    val conversationId: Int,
    val role: MessageRole,
    val content: String,
    val citations: String?, // JSON string
    val createdAt: java.util.Date,
    val isSynced: Boolean = false
)

data class BookmarkEntity(
    val id: Int,
    val messageId: Int,
    val conversationId: Int,
    val title: String,
    val content: String,
    val tags: String, // JSON array
    val createdAt: java.util.Date,
    val isSynced: Boolean = false
)

// TODO: Implement Room database and DAOs
interface OfflineDatabase {
    fun conversationDao(): ConversationDao
    fun messageDao(): MessageDao
    fun bookmarkDao(): BookmarkDao
}

interface ConversationDao {
    suspend fun insertOrUpdate(conversation: ConversationEntity)
    suspend fun getLocalOnly(): List<ConversationEntity>
}

interface MessageDao {
    suspend fun getPendingSync(): List<MessageEntity>
    suspend fun markSynced(messageId: Int)
}

interface BookmarkDao {
    suspend fun getPendingSync(): List<BookmarkEntity>
    suspend fun markSynced(bookmarkId: Int)
}