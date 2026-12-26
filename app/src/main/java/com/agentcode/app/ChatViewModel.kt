package com.agentcode.app

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.agentcode.app.core.ApiException
import com.agentcode.app.core.AppDefaults
import com.agentcode.app.core.ErrorTexts
import com.agentcode.app.core.Media
import com.agentcode.app.core.PendingFile
import com.agentcode.app.core.TtsManager
import com.agentcode.app.core.Utils
import com.agentcode.app.data.ApiConfig
import com.agentcode.app.data.ChatRepository
import com.agentcode.app.data.SettingsRepository
import com.agentcode.app.data.db.AttachmentEntity
import com.agentcode.app.data.db.ConversationEntity
import com.agentcode.app.data.db.MessageEntity
import com.agentcode.app.data.db.MessageWithAttachments
import com.agentcode.app.net.ChatRequest
import com.agentcode.app.net.KiloClient
import com.agentcode.app.net.StreamEvent
import com.agentcode.app.net.partsMessage
import com.agentcode.app.net.textMessage
import java.io.File
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Drives the chat screen: plain streaming chat, the 4-stage agent pipeline
 * (Analyze -> Plan -> Implement -> Review), conversation history and errors.
 */
class ChatViewModel(
    private val repo: ChatRepository,
    private val client: KiloClient,
    private val settings: SettingsRepository,
    private val tts: TtsManager
) : ViewModel() {

    // ---------------------------------------------------------------- model

    data class UiMessage(
        val id: String,
        val role: String,
        val content: String,
        val isError: Boolean,
        val stepId: String?,
        val stepStatus: String?,
        val timestamp: Long,
        val attachments: List<AttachmentEntity>
    )

    data class StreamingBubble(
        val id: String,
        val stepId: String?,
        val text: String
    )

    data class UiState(
        val conversationId: String? = null,
        val conversationTitle: String = "",
        val mode: String = AppDefaults.MODE_CHAT,
        val modelLabel: String = "",
        val messages: List<UiMessage> = emptyList(),
        val streaming: StreamingBubble? = null,
        val generating: Boolean = false,
        val error: String? = null,
        val needsKey: Boolean = false,
        /** Id of the message currently being read aloud (null = silent). */
        val speakingMessageId: String? = null
    )

    private val _state = MutableStateFlow(UiState())
    val state: StateFlow<UiState> = _state.asStateFlow()

    val history: StateFlow<List<ConversationEntity>> = repo.conversations()
        .catch { emit(emptyList()) }
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    private var observeJob: Job? = null
    private var generationJob: Job? = null

    /** Guarantees strictly monotonic timestamps so Room ordering is stable. */
    private val tsLock = Any()
    private var lastTs = 0L

    init {
        viewModelScope.launch {
            settings.flow.collect { cfg ->
                _state.update { it.copy(modelLabel = Utils.modelLabel(cfg.model)) }
            }
        }
        // Clear the speaking indicator when playback ends on its own.
        viewModelScope.launch {
            tts.speaking.collect { active ->
                if (!active) _state.update { it.copy(speakingMessageId = null) }
            }
        }
    }

    override fun onCleared() {
        tts.stop()
        super.onCleared()
    }

    private fun nextTimestamp(): Long = synchronized(tsLock) {
        val now = System.currentTimeMillis()
        lastTs = maxOf(now, lastTs + 1)
        lastTs
    }

    private fun MessageWithAttachments.toUiMessage(): UiMessage = UiMessage(
        id = message.id,
        role = message.role,
        content = message.content,
        isError = message.isError,
        stepId = message.stepId,
        stepStatus = message.stepStatus,
        timestamp = message.timestamp,
        attachments = attachments
    )

    // ------------------------------------------------------------- public API

    fun setMode(mode: String) {
        if (_state.value.generating) return
        if (mode == _state.value.mode) return
        _state.update { it.copy(mode = mode) }
        val cid = _state.value.conversationId ?: return
        viewModelScope.launch { repo.setConversationMode(cid, mode) }
    }

    fun newChat(mode: String = _state.value.mode) {
        generationJob?.cancel()
        observeJob?.cancel()
        _state.value = UiState(mode = mode, modelLabel = _state.value.modelLabel)
    }

    fun openConversation(id: String) {
        generationJob?.cancel()
        _state.update {
            it.copy(
                conversationId = id,
                messages = emptyList(),
                streaming = null,
                error = null,
                generating = false,
                needsKey = false
            )
        }
        observeConversationInternal(id)
    }

    fun send(text: String, files: List<PendingFile>) {
        val trimmed = text.trim()
        if (trimmed.isEmpty() && files.isEmpty()) return
        if (_state.value.generating) return

        generationJob = viewModelScope.launch {
            val cfg = settings.snapshot()
            if (cfg.apiKey.isBlank()) {
                _state.update {
                    it.copy(
                        error = "Add your Kilo Gateway API key in Settings to start chatting.",
                        needsKey = true
                    )
                }
                return@launch
            }
            _state.update { it.copy(generating = true, error = null, needsKey = false) }

            val convId = _state.value.conversationId ?: run {
                val title = deriveTitle(trimmed, files)
                val id = repo.createConversation(_state.value.mode, title, nextTimestamp())
                _state.update { it.copy(conversationId = id) }
                observeConversationInternal(id)
                id
            }

            val userMsg = repo.insertUserMessage(convId, trimmed, files, nextTimestamp())
            runTurn(convId, cfg, userMsg)
        }
    }

    /** Re-runs the generation for the last user turn: stale replies are deleted first. */
    fun regenerate() {
        val s = _state.value
        if (s.generating) return
        val cid = s.conversationId ?: return
        val lastUser = s.messages.lastOrNull { it.role == "user" } ?: return
        relaunchFromUser(cid, lastUser.id, lastUser.timestamp, editedText = null)
    }

    /** Edits a previous user message, removes everything after it, and sends it again. */
    fun editAndResend(messageId: String, newText: String) {
        val clean = newText.trim()
        if (clean.isEmpty()) return
        if (_state.value.generating) return
        val cid = _state.value.conversationId ?: return
        relaunchFromUser(cid, messageId, null, editedText = clean)
    }

    private fun relaunchFromUser(cid: String, messageId: String, ts: Long?, editedText: String?) {
        generationJob = viewModelScope.launch {
            val cfg = settings.snapshot()
            if (cfg.apiKey.isBlank()) {
                _state.update {
                    it.copy(
                        error = "Add your Kilo Gateway API key in Settings to start chatting.",
                        needsKey = true
                    )
                }
                return@launch
            }
            val target = repo.messageById(messageId)
            if (target == null || target.role != "user" || target.conversationId != cid) {
                _state.update { it.copy(error = "That message is no longer available.") }
                return@launch
            }
            val userMsg = if (editedText != null) {
                repo.updateMessageContent(messageId, editedText)
                target.copy(content = editedText)
            } else {
                target
            }
            _state.update { it.copy(generating = true, error = null, needsKey = false) }
            val cutoff = ts ?: target.timestamp
            repo.deleteMessagesAfter(cid, cutoff)
            runTurn(cid, cfg, userMsg)
        }
    }

    /** Shared send/regenerate body: runs the chat or agent pipeline for a user message. */
    private suspend fun runTurn(convId: String, cfg: ApiConfig, userMsg: MessageEntity) {
        stopSpeaking() // a new generation replaces whatever was being read aloud
        try {
            if (_state.value.mode == AppDefaults.MODE_AGENT) {
                runAgent(convId, cfg, userMsg)
            } else {
                runChat(convId, cfg, userMsg)
            }
        } catch (ce: CancellationException) {
            withContext(NonCancellable) {
                persistStreamingPartial(convId, stopped = true, failed = false, errorNote = null)
            }
            throw ce
        } catch (e: Exception) {
            val msg = ErrorTexts.exception(e)
            withContext(NonCancellable) {
                persistStreamingPartial(convId, stopped = false, failed = true, errorNote = msg)
            }
            _state.update { it.copy(error = msg) }
        } finally {
            _state.update { it.copy(generating = false, streaming = null) }
        }
    }

    fun stop() {
        generationJob?.cancel()
    }

    fun clearError() {
        _state.update { it.copy(error = null, needsKey = false) }
    }

    fun renameConversation(id: String, title: String) {
        val clean = title.trim()
        if (clean.isEmpty()) return
        viewModelScope.launch { repo.renameConversation(id, clean, nextTimestamp()) }
    }

    fun deleteConversation(id: String) {
        viewModelScope.launch {
            repo.deleteConversation(id)
            if (_state.value.conversationId == id) {
                newChat()
            }
        }
    }

    /** Pins/unpins a conversation (pinned ones sort to the top of the drawer). */
    fun togglePin(id: String) {
        val current = history.value.find { it.id == id }?.pinned ?: return
        viewModelScope.launch { repo.setPinned(id, !current) }
    }

    // ------------------------------------------------------------ voice / TTS

    /** Reads an assistant message aloud with the system TTS engine. */
    fun speakMessage(id: String, markdown: String) {
        if (_state.value.speakingMessageId == id) {
            stopSpeaking()
            return
        }
        val plain = Utils.plainTextFromMarkdown(markdown)
        if (plain.isEmpty()) {
            _state.update { it.copy(error = "Nothing to read aloud — this message has no text.") }
            return
        }
        val queued = tts.speak(plain)
        if (!queued) {
            _state.update {
                it.copy(error = "Text-to-speech is not available on this device.")
            }
            return
        }
        _state.update { it.copy(speakingMessageId = id) }
    }

    fun stopSpeaking() {
        tts.stop()
        _state.update { it.copy(speakingMessageId = null) }
    }

    // --------------------------------------------------------------- export

    /** Full conversation as Markdown, ready for the Android share sheet. */
    suspend fun exportConversation(id: String): String? {
        val conv = repo.conversationById(id) ?: return null
        val msgs = repo.listMessages(id)
        val model = settings.snapshot().model
        return buildString {
            appendLine("# ${conv.title}")
            appendLine()
            appendLine("_Exported from AgentCode · ${Utils.modelLabel(model)}_")
            appendLine()
            msgs.forEach { m ->
                when {
                    m.role == "user" -> {
                        appendLine("## You")
                        appendLine()
                        appendLine(m.content)
                        appendLine()
                    }

                    m.stepId != null -> {
                        appendLine("### ${AppDefaults.stepTitle(m.stepId)} step")
                        appendLine()
                        appendLine(m.content)
                        appendLine()
                    }

                    else -> {
                        appendLine("## AgentCode")
                        appendLine()
                        appendLine(m.content)
                        appendLine()
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- chat mode

    private suspend fun runChat(convId: String, cfg: ApiConfig, userMsg: MessageEntity) {
        val bubbleId = Utils.newId()
        _state.update { it.copy(streaming = StreamingBubble(bubbleId, null, "")) }

        val request = buildChatRequest(convId, cfg, userMsg)
        val full = StringBuilder()
        var lastEmit = 0L
        var cancelled = false

        client.chatStream(request, cfg).collect { event ->
            when (event) {
                is StreamEvent.Delta -> {
                    full.append(event.text)
                    val now = System.currentTimeMillis()
                    if (now - lastEmit > 80) {
                        lastEmit = now
                        _state.update { s -> s.copy(streaming = s.streaming?.copy(text = full.toString())) }
                    }
                }

                is StreamEvent.Finished -> {
                    if (event.cancelled) cancelled = true
                }
            }
        }
        _state.update { s -> s.copy(streaming = s.streaming?.copy(text = full.toString())) }

        if (cancelled) return

        if (full.isBlank()) {
            throw ApiException(
                0,
                "The model returned an empty response. Try again or pick another model in Settings."
            )
        }

        repo.insertAssistantMessage(
            conversationId = convId,
            content = full.toString().trim(),
            isError = false,
            stepId = null,
            stepStatus = null,
            now = nextTimestamp()
        )
    }

    // ------------------------------------------------------------ agent mode

    private suspend fun runAgent(convId: String, cfg: ApiConfig, userMsg: MessageEntity) {
        val images = repo.attachmentsFor(userMsg.id).filter { it.kind == "image" }
        val fileSection = repo.attachmentsFor(userMsg.id).filter { it.kind == "file" }
            .joinToString("\n\n") { att ->
                val body = Media.readTextCapped(File(att.localPath), 60_000)
                "Attached file ${att.name}:\n```\n$body\n```"
            }
        val taskPackage = buildString {
            append(userMsg.content.trim())
            if (fileSection.isNotEmpty()) append("\n\n").append(fileSection)
        }
        val outputs = StringBuilder()

        for (step in AppDefaults.AGENT_STEPS) {
            val bubbleId = Utils.newId()
            _state.update { it.copy(streaming = StreamingBubble(bubbleId, step.id, "")) }

            val userTurn: com.agentcode.app.net.ChatMessage =
                if (step.id == "analyze" && images.isNotEmpty()) {
                    val uris = images.take(3).mapNotNull { att ->
                        Media.imageBase64DataUri(File(att.localPath), att.mimeType)
                    }
                    if (uris.isEmpty()) textMessage("user", taskPackage)
                    else partsMessage("user", uris, taskPackage)
                } else {
                    textMessage("user", taskPackage)
                }

            val messages = buildList {
                add(textMessage("system", step.system))
                add(userTurn)
                if (outputs.isNotEmpty()) {
                    add(textMessage("assistant", Utils.headTruncate(outputs.toString(), 8_000)))
                }
                add(textMessage("user", step.instruction))
            }
            val request = ChatRequest(
                model = cfg.model,
                messages = messages,
                stream = true,
                temperature = cfg.temperature,
                maxTokens = cfg.maxTokens
            )

            val sb = StringBuilder()
            var lastEmit = 0L
            client.chatStream(request, cfg).collect { event ->
                if (event is StreamEvent.Delta) {
                    sb.append(event.text)
                    val now = System.currentTimeMillis()
                    if (now - lastEmit > 80) {
                        lastEmit = now
                        _state.update { s -> s.copy(streaming = s.streaming?.copy(text = sb.toString())) }
                    }
                }
            }
            _state.update { s -> s.copy(streaming = s.streaming?.copy(text = sb.toString())) }

            val stepOut = sb.toString().trim()
            if (stepOut.isEmpty()) {
                throw ApiException(
                    0,
                    "The ${step.title} step returned no content. Try again or switch models in Settings."
                )
            }

            repo.insertAssistantMessage(
                conversationId = convId,
                content = stepOut,
                isError = false,
                stepId = step.id,
                stepStatus = "done",
                now = nextTimestamp()
            )
            outputs.append("\n\n## Output of the ${step.title} step\n").append(stepOut)
        }
    }

    // ------------------------------------------------------------- request map

    private suspend fun buildChatRequest(
        convId: String,
        cfg: ApiConfig,
        userMsg: MessageEntity
    ): ChatRequest {
        val systemPrompt = buildString {
            append(AppDefaults.PERSONA)
            if (cfg.extraInstructions.isNotBlank()) {
                append("\n\nAdditional instructions from the user:\n")
                append(cfg.extraInstructions.trim())
            }
        }

        val history = repo.listMessages(convId)
            .dropLast(1)
            .filter { !it.isError }
            .filter { it.stepId == null || it.stepId == "implement" || it.stepId == "review" }
            .takeLast(24)

        val messages = buildList {
            add(textMessage("system", systemPrompt))
            history.forEach { m ->
                when (m.role) {
                    "user" -> {
                        val notes = repo.attachmentsFor(m.id)
                            .joinToString("") { a -> "\n[Attachment: ${a.name}]" }
                        add(textMessage("user", m.content + notes))
                    }

                    else -> add(textMessage("assistant", Utils.headTruncate(m.content, 4_000)))
                }
            }
            // The turn being sent now, with its attachments expanded.
            val images = repo.attachmentsFor(userMsg.id).filter { it.kind == "image" }
            val files = repo.attachmentsFor(userMsg.id).filter { it.kind == "file" }
            val fileText = files.joinToString("\n\n") { att ->
                val body = Media.readTextCapped(File(att.localPath), 60_000)
                "Attached file ${att.name}:\n```\n$body\n```"
            }
            val text = userMsg.content + if (fileText.isEmpty()) "" else "\n\n$fileText"
            if (images.isEmpty()) {
                add(textMessage("user", text))
            } else {
                val uris = images.take(3).mapNotNull { att ->
                    Media.imageBase64DataUri(File(att.localPath), att.mimeType)
                }
                if (uris.isEmpty()) add(textMessage("user", text))
                else add(partsMessage("user", uris, text))
            }
        }

        return ChatRequest(
            model = cfg.model,
            messages = messages,
            stream = true,
            temperature = cfg.temperature,
            maxTokens = cfg.maxTokens
        )
    }

    // ------------------------------------------------------------- persistence

    /** Saves whatever streamed before a stop/failure so the transcript stays honest. */
    private suspend fun persistStreamingPartial(
        convId: String,
        stopped: Boolean,
        failed: Boolean,
        errorNote: String?
    ) {
        val s = _state.value.streaming ?: return
        val text = s.text.trim()
        val content = buildString {
            append(text)
            if (failed && errorNote != null) {
                if (text.isNotEmpty()) append("\n\n---\n")
                append("**Error:** ").append(errorNote)
            }
        }
        if (content.isBlank()) return
        repo.insertAssistantMessage(
            conversationId = convId,
            content = content,
            isError = failed,
            stepId = s.stepId,
            stepStatus = when {
                failed -> "failed"
                stopped -> "stopped"
                else -> null
            },
            now = nextTimestamp()
        )
    }

    private fun observeConversationInternal(id: String) {
        observeJob?.cancel()
        observeJob = viewModelScope.launch {
            repo.observeConversation(id).collect { withMessages ->
                if (withMessages != null) {
                    _state.update {
                        it.copy(
                            conversationTitle = withMessages.conversation.title,
                            mode = withMessages.conversation.mode,
                            messages = withMessages.messages.map { m -> m.toUiMessage() }
                        )
                    }
                }
            }
        }
    }

    private fun deriveTitle(text: String, files: List<PendingFile>): String {
        val base = text.replace('\n', ' ').trim()
        return when {
            base.isNotEmpty() -> if (base.length > 48) base.take(48) + "…" else base
            files.isNotEmpty() -> files.first().name.take(48)
            else -> "New chat"
        }
    }
}
