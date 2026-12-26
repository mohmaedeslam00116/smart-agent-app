package com.agentcode.app

import android.app.Application
import android.content.Context
import com.agentcode.app.core.TtsManager
import com.agentcode.app.data.ChatRepository
import com.agentcode.app.data.SettingsRepository
import com.agentcode.app.data.db.AppDatabase
import com.agentcode.app.net.KiloClient

/** Manual dependency container — keeps the app tiny and build-simple. */
object ServiceLocator {

    private lateinit var appContext: Context

    fun init(context: Context) {
        appContext = context.applicationContext
    }

    val database: AppDatabase by lazy { AppDatabase.get(appContext) }
    val settingsRepository: SettingsRepository by lazy { SettingsRepository(appContext) }
    val kiloClient: KiloClient by lazy { KiloClient() }
    val chatRepository: ChatRepository by lazy { ChatRepository(database) }
    val ttsManager: TtsManager by lazy { TtsManager(appContext) }
}

class AgentCodeApp : Application() {
    override fun onCreate() {
        super.onCreate()
        ServiceLocator.init(this)
    }
}
