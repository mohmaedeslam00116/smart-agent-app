package com.agentcode.app.data

import com.agentcode.app.core.PendingFile
import com.agentcode.app.data.db.AppDatabase
import com.agentcode.app.data.db.AttachmentEntity
import com.agentcode.app.data.db.ConversationEntity
import com.agentcode.app.data.db.ConversationWithMessages
import com.agentcode.app.data.db.MessageEntity
import java.io.File
import kotlinx.coroutines.flow.Flow

/** All persistent operations for conversations, messages and attachments. */
class ChatRepository(private val db: AppDatabase) {

    private val conversationDao = db.conversationDao()
    private val messageDao = db.messageDao()

    // ---------------------------------------------------------------- flows

    fun conversations(): Flow<List<ConversationEntity>> = conversationDao.all()

    fun observeConversation(id: String): Flow<ConversationWithMessages?> =
        conversationDao.observeWithMessages(id)

    // ---------------------------------------------------------------- queries

    suspend fun listMessages(conversationId: String): List<MessageEntity> =
        messageDao.listFor(conversationId)

    suspend fun conversationById(id: String): ConversationEntity? =
        conversationDao.byId(id)

    suspend fun messageById(id: String): MessageEntity? = messageDao.byId(id)

    suspend fun attachmentsFor(messageId: String): List<AttachmentEntity> =
        messageDao.attachmentsFor(messageId)

    // ---------------------------------------------------------------- writes

    suspend fun createConversation(mode: String, title: String, now: Long): String {
        val id = newId()
        conversationDao.insert(
            ConversationEntity(id = id, title = title, mode = mode, createdAt = now, updatedAt = now)
        )
        return id
    }

    suspend fun insertUserMessage(
        conversationId: String,
        text: String,
        attachments: List<PendingFile>,
        now: Long
    ): MessageEntity {
        val messageId = newId()
        val entity = MessageEntity(
            id = messageId,
            conversationId = conversationId,
            role = "user",
            content = text,
            timestamp = now
        )
        messageDao.insert(entity)
        if (attachments.isNotEmpty()) {
            messageDao.insertAttachments(
                attachments.map { file ->
                    AttachmentEntity(
                        id = newId(),
                        messageId = messageId,
                        kind = file.kind,
                        name = file.name,
                        mimeType = file.mimeType,
                        localPath = file.localPath,
                        sizeBytes = file.sizeBytes
                    )
                }
            )
        }
        conversationDao.touch(conversationId, now)
        return entity
    }

    suspend fun insertAssistantMessage(
        conversationId: String,
        content: String,
        isError: Boolean,
        stepId: String?,
        stepStatus: String?,
        now: Long
    ) {
        messageDao.insert(
            MessageEntity(
                id = newId(),
                conversationId = conversationId,
                role = "assistant",
                content = content,
                isError = isError,
                stepId = stepId,
                stepStatus = stepStatus,
                timestamp = now
            )
        )
        conversationDao.touch(conversationId, now)
    }

    suspend fun renameConversation(id: String, title: String, now: Long) =
        conversationDao.rename(id, title, now)

    suspend fun setPinned(id: String, pinned: Boolean) = conversationDao.setPinned(id, pinned)

    /** Rewrites the text of an existing (user) message — part of edit-and-resend. */
    suspend fun updateMessageContent(id: String, content: String) =
        messageDao.updateContent(id, content)

    /** Removes every reply that arrived after the given timestamp (attachments cascade). */
    suspend fun deleteMessagesAfter(conversationId: String, ts: Long) =
        messageDao.deleteAfter(conversationId, ts)

    /** Deletes the conversation row (messages and attachment rows cascade) and removes
     *  attachment files from private storage. */
    suspend fun deleteConversation(id: String) {
        val paths = messageDao.attachmentPathsForConversation(id).map { it.localPath }
        conversationDao.delete(id)
        paths.forEach { path -> runCatching { File(path).delete() } }
    }

    suspend fun setConversationMode(id: String, mode: String) = conversationDao.setMode(id, mode)

    companion object {
        fun newId(): String = java.util.UUID.randomUUID().toString()
    }
}
