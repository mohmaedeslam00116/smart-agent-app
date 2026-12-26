package com.agentcode.app.ui

import androidx.compose.runtime.Composable
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import com.agentcode.app.ChatViewModel
import com.agentcode.app.ServiceLocator
import com.agentcode.app.SettingsViewModel

/** Root of the UI: chat screen + settings screen. */
@Composable
fun AppRoot() {
    val navController = rememberNavController()
    NavHost(navController = navController, startDestination = "chat") {
        composable("chat") {
            val vm: ChatViewModel = viewModel(
                key = "chat"
            ) {
                ChatViewModel(
                    ServiceLocator.chatRepository,
                    ServiceLocator.kiloClient,
                    ServiceLocator.settingsRepository,
                    ServiceLocator.ttsManager
                )
            }
            ChatScreen(
                vm = vm,
                onOpenSettings = { navController.navigate("settings") }
            )
        }
        composable("settings") {
            val vm: SettingsViewModel = viewModel(
                key = "settings"
            ) {
                SettingsViewModel(
                    ServiceLocator.settingsRepository,
                    ServiceLocator.kiloClient
                )
            }
            SettingsScreen(
                vm = vm,
                onBack = { navController.popBackStack() }
            )
        }
    }
}
