package com.agentcode.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import com.agentcode.app.ui.AgentCodeTheme
import com.agentcode.app.ui.AppRoot

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            AgentCodeTheme {
                AppRoot()
            }
        }
    }
}
