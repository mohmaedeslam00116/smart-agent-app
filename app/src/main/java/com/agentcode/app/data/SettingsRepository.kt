package com.agentcode.app.data

import android.content.Context
import androidx.datastore.preferences.core.doublePreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.agentcode.app.core.AppDefaults
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

private val Context.settingsStore by preferencesDataStore(name = "agentcode_settings")

/** Immutable snapshot of the gateway/API configuration. */
data class ApiConfig(
    val baseUrl: String = AppDefaults.DEFAULT_BASE_URL,
    val apiKey: String = "",
    val model: String = AppDefaults.DEFAULT_MODEL,
    val temperature: Double = AppDefaults.DEFAULT_TEMPERATURE,
    val maxTokens: Int = AppDefaults.DEFAULT_MAX_TOKENS,
    val extraInstructions: String = ""
)

class SettingsRepository(private val context: Context) {

    private object Keys {
        val BASE_URL = stringPreferencesKey("base_url")
        val API_KEY = stringPreferencesKey("api_key")
        val MODEL = stringPreferencesKey("model")
        val TEMPERATURE = doublePreferencesKey("temperature")
        val MAX_TOKENS = intPreferencesKey("max_tokens")
        val EXTRA = stringPreferencesKey("extra_instructions")
    }

    private val data = context.settingsStore.data

    val flow: Flow<ApiConfig> = data.map { p ->
        ApiConfig(
            baseUrl = p[Keys.BASE_URL] ?: AppDefaults.DEFAULT_BASE_URL,
            apiKey = p[Keys.API_KEY] ?: "",
            model = p[Keys.MODEL] ?: AppDefaults.DEFAULT_MODEL,
            temperature = p[Keys.TEMPERATURE] ?: AppDefaults.DEFAULT_TEMPERATURE,
            maxTokens = p[Keys.MAX_TOKENS] ?: AppDefaults.DEFAULT_MAX_TOKENS,
            extraInstructions = p[Keys.EXTRA] ?: ""
        )
    }

    suspend fun snapshot(): ApiConfig = flow.first()

    suspend fun setBaseUrl(value: String) = edit { it[Keys.BASE_URL] = value.trim() }

    suspend fun setApiKey(value: String) = edit { it[Keys.API_KEY] = value.trim() }

    suspend fun setModel(value: String) = edit { it[Keys.MODEL] = value.trim() }

    suspend fun setTemperature(value: Double) = edit { it[Keys.TEMPERATURE] = value }

    suspend fun setMaxTokens(value: Int) = edit { it[Keys.MAX_TOKENS] = value }

    suspend fun setExtraInstructions(value: String) = edit { it[Keys.EXTRA] = value }

    suspend fun restoreDefaults() {
        edit { prefs ->
            prefs.remove(Keys.BASE_URL)
            prefs.remove(Keys.MODEL)
            prefs.remove(Keys.TEMPERATURE)
            prefs.remove(Keys.MAX_TOKENS)
            prefs.remove(Keys.EXTRA)
            // Keep the API key: the user probably does not want to lose it.
        }
    }

    private suspend fun edit(block: (androidx.datastore.preferences.core.MutablePreferences) -> Unit) {
        context.settingsStore.edit(block)
    }
}
