package com.agentcode.app.ui

import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalNavigationDrawer
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import com.agentcode.app.ChatViewModel
import com.agentcode.app.core.AppDefaults
import com.agentcode.app.core.Media
import com.agentcode.app.core.PendingFile

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ChatScreen(
    vm: ChatViewModel,
    onOpenSettings: () -> Unit
) {
    val state by vm.state.collectAsState()
    val history by vm.history.collectAsState()
    val drawerState = rememberDrawerState(DrawerValue.Closed)
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    var input by rememberSaveable { mutableStateOf("") }
    var pending by remember { mutableStateOf(listOf<PendingFile>()) }

    val imagePicker = rememberLauncherForActivityResult(
        ActivityResultContracts.PickVisualMedia()
    ) { uri ->
        if (uri != null) {
            val imported = Media.importImage(context, uri)
            if (imported != null) {
                pending = pending + imported
            } else {
                Toast.makeText(context, "Could not load that image.", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val filePicker = rememberLauncherForActivityResult(
        ActivityResultContracts.GetContent()
    ) { uri ->
        if (uri != null) {
            val imported = Media.importFile(context, uri)
            if (imported != null) {
                pending = pending + imported
            } else {
                Toast.makeText(
                    context,
                    "Unsupported file type. Pick a text or code file.",
                    Toast.LENGTH_SHORT
                ).show()
            }
        }
    }

    ModalNavigationDrawer(
        drawerState = drawerState,
        drawerContent = {
            HistoryDrawer(
                conversations = history,
                activeId = state.conversationId,
                onNewChat = {
                    vm.newChat()
                    scope.launch { drawerState.close() }
                },
                onOpen = { id ->
                    vm.openConversation(id)
                    scope.launch { drawerState.close() }
                },
                onRename = { id, title -> vm.renameConversation(id, title) },
                onDelete = { id -> vm.deleteConversation(id) }
            )
        }
    ) {
        Scaffold(
            topBar = {
                TopAppBar(
                    title = {
                        Column {
                            Text(
                                text = "AgentCode",
                                style = MaterialTheme.typography.titleLarge,
                                fontWeight = FontWeight.SemiBold
                            )
                            Text(
                                text = buildString {
                                    if (state.modelLabel.isNotEmpty()) append(state.modelLabel)
                                    if (state.conversationTitle.isNotEmpty()) {
                                        if (isNotEmpty()) append(" · ")
                                        append(state.conversationTitle)
                                    }
                                },
                                style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                                maxLines = 1
                            )
                        }
                    },
                    navigationIcon = {
                        IconButton(onClick = { scope.launch { drawerState.open() } }) {
                            Icon(Icons.Rounded.Menu, contentDescription = "Chat history")
                        }
                    },
                    actions = {
                        ModePill(
                            label = "Chat",
                            selected = state.mode == AppDefaults.MODE_CHAT,
                            onClick = { vm.setMode(AppDefaults.MODE_CHAT) }
                        )
                        Spacer(Modifier.width(6.dp))
                        ModePill(
                            label = "Agent",
                            selected = state.mode == AppDefaults.MODE_AGENT,
                            onClick = { vm.setMode(AppDefaults.MODE_AGENT) }
                        )
                        Spacer(Modifier.width(6.dp))
                        IconButton(onClick = onOpenSettings) {
                            Icon(Icons.Rounded.Settings, contentDescription = "Settings")
                        }
                    }
                )
            }
        ) { padding ->
            Column(
                Modifier
                    .fillMaxSize()
                    .padding(padding)
                    .imePadding()
            ) {
                state.error?.let { errorText ->
                    ErrorBanner(
                        error = errorText,
                        needsKey = state.needsKey,
                        onOpenSettings = onOpenSettings,
                        onDismiss = { vm.clearError() }
                    )
                }

                Box(Modifier.weight(1f)) {
                    if (state.messages.isEmpty() && state.streaming == null && !state.generating) {
                        EmptyState(
                            mode = state.mode,
                            onSuggestion = { input = it }
                        )
                    }
                    MessageList(
                        state = state,
                        modifier = Modifier.fillMaxSize()
                    )
                }

                InputBar(
                    value = input,
                    onValueChange = { input = it },
                    pending = pending,
                    onRemoveAttachment = { file -> pending = pending - file },
                    onAttachImage = {
                        imagePicker.launch(
                            PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                        )
                    },
                    onAttachFile = { filePicker.launch("*/*") },
                    generating = state.generating,
                    onSend = {
                        vm.send(input, pending)
                        input = ""
                        pending = emptyList()
                    },
                    onStop = { vm.stop() }
                )
            }
        }
    }
}

/** Small pill used for the Chat/Agent mode switch in the top bar. */
@Composable
private fun ModePill(label: String, selected: Boolean, onClick: () -> Unit) {
    androidx.compose.material3.Surface(
        shape = androidx.compose.foundation.shape.RoundedCornerShape(16.dp),
        color = if (selected) {
            MaterialTheme.colorScheme.primaryContainer
        } else {
            androidx.compose.ui.graphics.Color.Transparent
        },
        border = androidx.compose.foundation.BorderStroke(
            width = 1.dp,
            color = if (selected) {
                androidx.compose.ui.graphics.Color.Transparent
            } else {
                MaterialTheme.colorScheme.outlineVariant
            }
        ),
        onClick = onClick
    ) {
        Text(
            text = label,
            modifier = Modifier.padding(horizontal = 10.dp, vertical = 5.dp),
            style = MaterialTheme.typography.labelMedium,
            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
            color = if (selected) {
                MaterialTheme.colorScheme.onPrimaryContainer
            } else {
                MaterialTheme.colorScheme.onSurfaceVariant
            }
        )
    }
}
