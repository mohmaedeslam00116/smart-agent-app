package com.agentcode.app

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.agentcode.app.core.AppDefaults
import com.agentcode.app.core.ErrorTexts
import com.agentcode.app.data.SettingsRepository
import com.agentcode.app.net.KiloClient
import com.agentcode.app.net.ModelInfo
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** Backs the Settings screen: gateway config, model catalog and connection test. */
class SettingsViewModel(
    private val settings: SettingsRepository,
    private val client: KiloClient
) : ViewModel() {

    data class UiState(
        val baseUrl: String = AppDefaults.DEFAULT_BASE_URL,
        val apiKey: String = "",
        val model: String = AppDefaults.DEFAULT_MODEL,
        val temperature: Float = AppDefaults.DEFAULT_TEMPERATURE.toFloat(),
        val maxTokensText: String = AppDefaults.DEFAULT_MAX_TOKENS.toString(),
        val extra: String = "",
        val models: List<ModelInfo> = emptyList(),
        val loadingModels: Boolean = false,
        val modelsError: String? = null,
        val testing: Boolean = false,
        val testResult: String? = null
    )

    private val _state = MutableStateFlow(UiState())
    val state: StateFlow<UiState> = _state.asStateFlow()

    init {
        // Load once; the screen edits local state and persists on change.
        viewModelScope.launch {
            val cfg = settings.snapshot()
            _state.update {
                it.copy(
                    baseUrl = cfg.baseUrl,
                    apiKey = cfg.apiKey,
                    model = cfg.model,
                    temperature = cfg.temperature.toFloat(),
                    maxTokensText = cfg.maxTokens.toString(),
                    extra = cfg.extraInstructions
                )
            }
        }
    }

    fun setBaseUrl(v: String) {
        _state.update { it.copy(baseUrl = v) }
        persist { settings.setBaseUrl(v) }
    }

    fun setApiKey(v: String) {
        _state.update { it.copy(apiKey = v) }
        persist { settings.setApiKey(v) }
    }

    fun setModel(v: String) {
        _state.update { it.copy(model = v) }
        persist { settings.setModel(v) }
    }

    fun setTemperature(v: Float) {
        _state.update { it.copy(temperature = v) }
        persist { settings.setTemperature(v.toDouble()) }
    }

    fun setMaxTokensText(v: String) {
        val clean = v.filter { c -> c.isDigit() }.take(7)
        _state.update { it.copy(maxTokensText = clean) }
        val parsed = clean.toIntOrNull()
        if (parsed != null && parsed > 0) {
            persist { settings.setMaxTokens(parsed.coerceAtMost(200_000)) }
        }
    }

    fun setExtra(v: String) {
        _state.update { it.copy(extra = v) }
        persist { settings.setExtraInstructions(v) }
    }

    fun restoreDefaults() {
        viewModelScope.launch {
            settings.restoreDefaults()
            val cfg = settings.snapshot()
            _state.update {
                it.copy(
                    baseUrl = cfg.baseUrl,
                    model = cfg.model,
                    temperature = cfg.temperature.toFloat(),
                    maxTokensText = cfg.maxTokens.toString(),
                    extra = cfg.extraInstructions,
                    testResult = null
                )
            }
        }
    }

    fun clearTestResult() {
        _state.update { it.copy(testResult = null) }
    }

    fun refreshModels() {
        viewModelScope.launch {
            _state.update { it.copy(loadingModels = true, modelsError = null) }
            try {
                val cfg = settings.snapshot()
                val models = client.listModels(cfg).sortedBy { m -> m.id.lowercase() }
                _state.update { it.copy(models = models, loadingModels = false) }
            } catch (e: Exception) {
                _state.update {
                    it.copy(loadingModels = false, modelsError = ErrorTexts.exception(e))
                }
            }
        }
    }

    fun testConnection() {
        viewModelScope.launch {
            _state.update { it.copy(testing = true, testResult = null) }
            try {
                val cfg = settings.snapshot()
                val models = client.listModels(cfg).sortedBy { m -> m.id.lowercase() }
                val validation = client.validateModel(cfg)
                _state.update {
                    it.copy(
                        testing = false,
                        testResult = "Connected — ${models.size} models available. $validation",
                        models = models
                    )
                }
            } catch (e: Exception) {
                _state.update { it.copy(testing = false, testResult = ErrorTexts.exception(e)) }
            }
        }
    }

    private fun persist(block: suspend () -> Unit) {
        viewModelScope.launch { block() }
    }
}
