package com.agentcode.app.data.db

import androidx.room.ColumnInfo
import androidx.room.Embedded
import androidx.room.Entity
import androidx.room.ForeignKey
import androidx.room.Index
import androidx.room.PrimaryKey
import androidx.room.Relation

@Entity(tableName = "conversations")
data class ConversationEntity(
    @PrimaryKey val id: String,
    val title: String,
    /** "chat" or "agent" — the mode this conversation runs in. */
    val mode: String,
    val createdAt: Long,
    val updatedAt: Long,
    /** Pinned conversations float to the top of the history drawer. The defaultValue
     *  mirrors MIGRATION_1_2's "DEFAULT 0" so Room's post-migration schema check passes. */
    @ColumnInfo(defaultValue = "0")
    val pinned: Boolean = false
)

@Entity(
    tableName = "messages",
    foreignKeys = [
        ForeignKey(
            entity = ConversationEntity::class,
            parentColumns = ["id"],
            childColumns = ["conversationId"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [Index("conversationId")]
)
data class MessageEntity(
    @PrimaryKey val id: String,
    val conversationId: String,
    /** "user" or "assistant". */
    val role: String,
    val content: String,
    val isError: Boolean = false,
    /** For agent mode: "analyze" | "plan" | "implement" | "review". Null for regular turns. */
    val stepId: String? = null,
    /** For agent steps: "done" | "failed" | "stopped". */
    val stepStatus: String? = null,
    val timestamp: Long
)

@Entity(
    tableName = "attachments",
    foreignKeys = [
        ForeignKey(
            entity = MessageEntity::class,
            parentColumns = ["id"],
            childColumns = ["messageId"],
            onDelete = ForeignKey.CASCADE
        )
    ],
    indices = [Index("messageId")]
)
data class AttachmentEntity(
    @PrimaryKey val id: String,
    val messageId: String,
    /** "image" or "file". */
    val kind: String,
    val name: String,
    val mimeType: String,
    /** Absolute path of the copy stored inside the app's private storage. */
    val localPath: String,
    val sizeBytes: Long
)

data class MessageWithAttachments(
    @Embedded val message: MessageEntity,
    @Relation(parentColumn = "id", entityColumn = "messageId")
    val attachments: List<AttachmentEntity>
)

data class ConversationWithMessages(
    @Embedded val conversation: ConversationEntity,
    @Relation(
        entity = MessageEntity::class,
        parentColumn = "id",
        entityColumn = "conversationId"
    )
    val messages: List<MessageWithAttachments>
)
