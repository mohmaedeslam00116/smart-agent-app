package com.agentcode.app.net

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.add
import kotlinx.serialization.json.addJsonObject
import kotlinx.serialization.json.buildJsonArray
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

/**
 * One chat message of an OpenAI-compatible request. [content] is either a plain string
 * (text turn) or a JSON array of content parts (text + image_url, vision turn).
 */
@Serializable
data class ChatMessage(
    val role: String,
    val content: JsonElement
)

@Serializable
data class ChatRequest(
    val model: String,
    val messages: List<ChatMessage>,
    /** Always true in this app; no default so it is always serialized. */
    val stream: Boolean,
    val temperature: Double? = null,
    @SerialName("max_tokens") val maxTokens: Int? = null
)

// ------------------------------------------------------------- streaming SSE

@Serializable
data class ChatChunk(
    val id: String? = null,
    val model: String? = null,
    val choices: List<ChunkChoice> = emptyList(),
    val usage: Usage? = null
)

@Serializable
data class ChunkChoice(
    val index: Int = 0,
    val delta: Delta = Delta(),
    @SerialName("finish_reason") val finishReason: String? = null
)

@Serializable
data class Delta(
    val role: String? = null,
    val content: String? = null
)

@Serializable
data class Usage(
    @SerialName("prompt_tokens") val promptTokens: Int? = null,
    @SerialName("completion_tokens") val completionTokens: Int? = null,
    @SerialName("total_tokens") val totalTokens: Int? = null
)

// ------------------------------------------------------------------ catalog

@Serializable
data class ModelsResponse(
    val data: List<ModelInfo> = emptyList()
)

@Serializable
data class ModelInfo(
    val id: String,
    val name: String? = null,
    @SerialName("owned_by") val ownedBy: String? = null,
    @SerialName("context_length") val contextLength: Long? = null
)

@Serializable
data class ValidateRequest(
    val model: String
)

// ---------------------------------------------------------------- builders

fun textMessage(role: String, text: String): ChatMessage =
    ChatMessage(role = role, content = JsonPrimitive(text))

/** Builds a vision message: image parts first, then the text part. */
fun partsMessage(role: String, imageDataUris: List<String>, text: String): ChatMessage =
    ChatMessage(
        role = role,
        content = buildJsonArray {
            imageDataUris.forEach { uri ->
                addJsonObject {
                    put("type", "image_url")
                    putJsonObject("image_url") {
                        put("url", uri)
                    }
                }
            }
            addJsonObject {
                put("type", "text")
                put("text", text)
            }
        }
    )

/** Events emitted while consuming an SSE chat completion stream. */
sealed class StreamEvent {
    data class Delta(val text: String) : StreamEvent()
    data class Finished(
        val finishReason: String?,
        val usage: Usage?,
        val cancelled: Boolean
    ) : StreamEvent()
}
