package com.agentcode.app.core

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Thin wrapper around the system Android text-to-speech engine. Uses no network,
 * no extra permissions and no API keys. Exposes a [speaking] flow so the UI can
 * flip its speaker icon back to idle when playback finishes on its own.
 */
class TtsManager(context: Context) {

    private val appContext = context.applicationContext

    private val speakingFlow = MutableStateFlow(false)
    val speaking: StateFlow<Boolean> = speakingFlow.asStateFlow()

    @Volatile
    private var engine: TextToSpeech? = null

    /** MIN_VALUE = "still initializing". */
    @Volatile
    private var initResult: Int = Int.MIN_VALUE

    private val listener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String?) {
            speakingFlow.value = true
        }

        override fun onDone(utteranceId: String?) {
            speakingFlow.value = false
        }

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String?) {
            speakingFlow.value = false
        }

        override fun onError(utteranceId: String?, errorCode: Int) {
            speakingFlow.value = false
        }
    }

    init {
        val tts = TextToSpeech(appContext) { status ->
            initResult = status
            if (status == TextToSpeech.SUCCESS) {
                engine?.let { e ->
                    runCatching { e.setLanguage(Locale.getDefault()) }
                    e.setOnUtteranceProgressListener(listener)
                }
            }
        }
        engine = tts
    }

    /** Queues [text] for playback. Returns false when the engine is missing/failed. */
    fun speak(text: String): Boolean {
        val tts = engine ?: return false
        if (initResult != TextToSpeech.SUCCESS) return false
        val clean = text.trim()
        if (clean.isEmpty()) return false
        // The engine chokes on very long strings — cap the spoken portion.
        val capped = if (clean.length > MAX_SPEECH) clean.take(MAX_SPEECH) + "…" else clean
        val result = tts.speak(capped, TextToSpeech.QUEUE_FLUSH, null, UTTERANCE_ID)
        return result == TextToSpeech.SUCCESS
    }

    fun stop() {
        runCatching { engine?.stop() }
        speakingFlow.value = false
    }

    fun shutdown() {
        runCatching { engine?.stop() }
        runCatching { engine?.shutdown() }
        engine = null
        speakingFlow.value = false
    }

    private companion object {
        const val UTTERANCE_ID = "agentcode-message"
        const val MAX_SPEECH = 3_800
    }
}
