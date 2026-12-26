package com.agentcode.app.data.db

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Transaction
import kotlinx.coroutines.flow.Flow

@Dao
interface ConversationDao {

    @Query("SELECT * FROM conversations ORDER BY updatedAt DESC")
    fun all(): Flow<List<ConversationEntity>>

    @Transaction
    @Query("SELECT * FROM conversations WHERE id = :id")
    fun observeWithMessages(id: String): Flow<ConversationWithMessages?>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insert(conversation: ConversationEntity)

    @Query("UPDATE conversations SET title = :title, updatedAt = :now WHERE id = :id")
    suspend fun rename(id: String, title: String, now: Long)

    @Query("UPDATE conversations SET mode = :mode WHERE id = :id")
    suspend fun setMode(id: String, mode: String)

    @Query("UPDATE conversations SET updatedAt = :now WHERE id = :id")
    suspend fun touch(id: String, now: Long)

    @Query("DELETE FROM conversations WHERE id = :id")
    suspend fun delete(id: String)
}

@Dao
interface MessageDao {

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insert(message: MessageEntity)

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertAttachments(attachments: List<AttachmentEntity>)

    @Query("SELECT * FROM messages WHERE conversationId = :conversationId ORDER BY timestamp ASC")
    suspend fun listFor(conversationId: String): List<MessageEntity>

    @Query("SELECT * FROM attachments WHERE messageId = :messageId")
    suspend fun attachmentsFor(messageId: String): List<AttachmentEntity>

    @Query(
        "SELECT * FROM attachments WHERE messageId IN " +
            "(SELECT id FROM messages WHERE conversationId = :conversationId)"
    )
    suspend fun attachmentPathsForConversation(conversationId: String): List<AttachmentEntity>

    @Query("DELETE FROM messages WHERE id = :id")
    suspend fun delete(id: String)
}
