package com.agentcode.app.ui

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalNavigationDrawer
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import com.agentcode.app.ChatViewModel
import com.agentcode.app.core.AppDefaults
import com.agentcode.app.core.Media
import com.agentcode.app.core.PendingFile
import java.util.Locale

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
    val clipboardManager = LocalClipboardManager.current

    var input by rememberSaveable { mutableStateOf("") }
    var pending by remember { mutableStateOf(listOf<PendingFile>()) }
    var editTarget by remember { mutableStateOf<ChatViewModel.UiMessage?>(null) }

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

    // On-device speech recognition: tap the mic, speak, the transcript lands in
    // the input field. Uses the system speech service — no extra permission needed.
    val speechPicker = rememberLauncherForActivityResult(
        ActivityResultContracts.StartActivityForResult()
    ) { result ->
        if (result.resultCode == Activity.RESULT_OK) {
            val heard = result.data
                ?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                ?.firstOrNull()
                ?.trim()
            if (!heard.isNullOrEmpty()) {
                input = if (input.isBlank()) heard else "$input $heard"
            } else {
                Toast.makeText(context, "Didn't catch that. Try again.", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val startVoiceInput = {
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
            )
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault().toLanguageTag())
            putExtra(RecognizerIntent.EXTRA_PROMPT, "Speak your message…")
        }
        try {
            speechPicker.launch(intent)
        } catch (e: ActivityNotFoundException) {
            Toast.makeText(
                context,
                "Voice input is not available on this device.",
                Toast.LENGTH_SHORT
            ).show()
        }
    }

    fun shareText(subject: String, text: String) {
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_SUBJECT, subject)
            putExtra(Intent.EXTRA_TEXT, text)
        }
        context.startActivity(Intent.createChooser(intent, "Share chat"))
    }

    val messageActions = MessageActions(
        onCopy = { text ->
            clipboardManager.setText(AnnotatedString(text))
            Toast.makeText(context, "Copied", Toast.LENGTH_SHORT).show()
        },
        onShare = { text -> shareText("AgentCode message", text) },
        onSpeak = { id, markdown -> vm.speakMessage(id, markdown) },
        onEdit = { msg -> editTarget = msg },
        onRegenerate = { vm.regenerate() }
    )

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
                onDelete = { id -> vm.deleteConversation(id) },
                onPinToggle = { id -> vm.togglePin(id) },
                onShare = { id ->
                    scope.launch {
                        val md = vm.exportConversation(id)
                        if (md != null) {
                            shareText("AgentCode chat", md)
                        } else {
                            Toast.makeText(context, "Nothing to share yet.", Toast.LENGTH_SHORT).show()
                        }
                    }
                }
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
                        if (state.conversationId != null && state.messages.isNotEmpty()) {
                            IconButton(
                                onClick = {
                                    val id = state.conversationId
                                    if (id != null) {
                                        scope.launch {
                                            val md = vm.exportConversation(id)
                                            if (md != null) shareText("AgentCode chat", md)
                                        }
                                    }
                                }
                            ) {
                                Icon(Icons.Rounded.Share, contentDescription = "Share chat")
                            }
                        }
                        Spacer(Modifier.width(2.dp))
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
                        actions = messageActions,
                        speakingMessageId = state.speakingMessageId,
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
                    onVoiceInput = startVoiceInput,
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

    editTarget?.let { msg ->
        var draft by remember(msg.id) { mutableStateOf(msg.content) }
        AlertDialog(
            onDismissRequest = { editTarget = null },
            title = { Text("Edit message") },
            text = {
                OutlinedTextField(
                    value = draft,
                    onValueChange = { draft = it },
                    modifier = Modifier.fillMaxWidth(),
                    maxLines = 8
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        vm.editAndResend(msg.id, draft)
                        editTarget = null
                    }
                ) { Text("Save & resend") }
            },
            dismissButton = {
                TextButton(onClick = { editTarget = null }) { Text("Cancel") }
            }
        )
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
