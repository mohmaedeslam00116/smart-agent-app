package com.agentcode.app.net

import com.agentcode.app.core.ApiException
import com.agentcode.app.data.ApiConfig
import java.io.IOException
import kotlin.coroutines.coroutineContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.jsonObject
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import java.util.concurrent.TimeUnit

/**
 * Minimal OpenAI-compatible client for the Kilo AI Gateway
 * (https://ai-gateway.kilo.ai/api/v1). Works with any OpenAI-compatible
 * endpoint that exposes /models and /chat/completions.
 */
class KiloClient {

    private val http: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(300, TimeUnit.SECONDS)
        .writeTimeout(60, TimeUnit.SECONDS)
        .retryOnConnectionFailure(true)
        .build()

    private val json: Json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = false
        isLenient = true
    }

    // ---------------------------------------------------------------- catalog

    suspend fun listModels(cfg: ApiConfig): List<ModelInfo> = withContext(Dispatchers.IO) {
        val builder = Request.Builder()
            .url(endpoint(cfg, "/models"))
            .get()
        if (cfg.apiKey.isNotBlank()) {
            builder.header("Authorization", "Bearer ${cfg.apiKey.trim()}")
        }
        http.newCall(builder.build()).execute().use { res ->
            val text = res.bodyString()
            if (!res.isSuccessful) throw ApiException(res.code, extractMessage(text))
            json.decodeFromString(ModelsResponse.serializer(), text).data
        }
    }

    /** POST /models/validate — verifies auth and that the configured model is usable. */
    suspend fun validateModel(cfg: ApiConfig): String = withContext(Dispatchers.IO) {
        val payload = json.encodeToString(
            ValidateRequest.serializer(),
            ValidateRequest(cfg.model)
        )
        val call = http.newCall(
            Request.Builder()
                .url(endpoint(cfg, "/models/validate"))
                .post(payload.toRequestBody(JSON_TYPE))
                .header("Authorization", "Bearer ${cfg.apiKey.trim()}")
                .build()
        )
        call.execute().use { res ->
            val text = res.bodyString()
            if (!res.isSuccessful) throw ApiException(res.code, extractMessage(text))
            "Model '${cfg.model}' is valid and available."
        }
    }

    // ---------------------------------------------------------------- stream

    /**
     * Streams a chat completion. The flow runs on Dispatchers.IO; cancelling the
     * collecting coroutine cancels the underlying HTTP call.
     */
    fun chatStream(request: ChatRequest, cfg: ApiConfig): Flow<StreamEvent> = flow {
        val payload = json.encodeToString(ChatRequest.serializer(), request)
        val call = http.newCall(
            Request.Builder()
                .url(endpoint(cfg, "/chat/completions"))
                .post(payload.toRequestBody(JSON_TYPE))
                .header("Authorization", "Bearer ${cfg.apiKey.trim()}")
                .header("Accept", "text/event-stream")
                .build()
        )
        // If the collector is cancelled, cancel the in-flight call.
        coroutineContext[Job]?.invokeOnCompletion { call.cancel() }

        val response: Response
        try {
            response = call.execute()
        } catch (e: IOException) {
            if (call.isCanceled()) return@flow
            throw e
        }

        response.use {
            if (!it.isSuccessful) {
                val text = it.bodyString()
                throw ApiException(it.code, extractMessage(text))
            }
            val source = it.body?.source()
                ?: throw ApiException(it.code, "Empty response body")

            var finishReason: String? = null
            var usage: Usage? = null
            var cancelled = false

            try {
                while (true) {
                    val line = source.readUtf8Line() ?: break
                    if (!line.startsWith("data:")) continue
                    val data = line.substring(5).trim()
                    if (data.isEmpty()) continue
                    if (data == "[DONE]") break
                    val chunk = try {
                        json.decodeFromString(ChatChunk.serializer(), data)
                    } catch (e: Exception) {
                        null
                    } ?: continue

                    chunk.usage?.let { usage = it }
                    val choice = chunk.choices.firstOrNull() ?: continue
                    choice.finishReason?.let { finishReason = it }
                    val text = choice.delta.content
                    if (text != null) {
                        emit(StreamEvent.Delta(text))
                    }
                }
            } catch (e: IOException) {
                if (call.isCanceled()) {
                    cancelled = true
                } else {
                    throw e
                }
            }

            emit(StreamEvent.Finished(finishReason, usage, cancelled))
        }
    }.flowOn(Dispatchers.IO)

    // ---------------------------------------------------------------- helpers

    private fun endpoint(cfg: ApiConfig, path: String): String =
        cfg.baseUrl.trim().trimEnd('/') + path

    private fun Response.bodyString(): String =
        try {
            this.body?.string().orEmpty()
        } catch (e: Exception) {
            ""
        }

    /** Pulls a human message out of common error body shapes: {"error":{"message":...}}. */
    private fun extractMessage(body: String): String {
        if (body.isBlank()) return "Unknown error"
        return try {
            val root = json.parseToJsonElement(body).jsonObject
            val err = root["error"]
            val msg: String? = when (err) {
                is JsonObject -> {
                    (err["message"] as? JsonPrimitive)?.content
                        ?: (err["title"] as? JsonPrimitive)?.content
                }
                is JsonPrimitive -> err.content
                else -> null
            }
            msg
                ?: (root["message"] as? JsonPrimitive)?.content
                ?: body.take(200)
        } catch (e: Exception) {
            body.take(200)
        }
    }

    private companion object {
        val JSON_TYPE = "application/json; charset=utf-8".toMediaType()
    }
}
