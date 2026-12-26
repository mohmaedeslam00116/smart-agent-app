package com.agentcode.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Code
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.ExpandLess
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Stop
import androidx.compose.material.icons.rounded.VolumeUp
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.foundation.Image
import com.agentcode.app.ChatViewModel
import com.agentcode.app.core.AppDefaults
import com.agentcode.app.core.Media
import com.agentcode.app.core.Utils
import com.agentcode.app.data.db.AttachmentEntity
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

// ---------------------------------------------------------------- list

/** Callback bundle for the per-message action rows (copy / speak / share / edit / regenerate). */
class MessageActions(
    val onCopy: (String) -> Unit,
    val onShare: (String) -> Unit,
    val onSpeak: (String, String) -> Unit,
    val onEdit: (ChatViewModel.UiMessage) -> Unit,
    val onRegenerate: () -> Unit
)

@Composable
fun MessageList(
    state: ChatViewModel.UiState,
    actions: MessageActions,
    speakingMessageId: String?,
    modifier: Modifier = Modifier
) {
    val listState = rememberLazyListState()
    val streamLength = state.streaming?.text?.length ?: 0

    LaunchedEffect(state.messages.size, streamLength) {
        val info = listState.layoutInfo
        if (info.totalItemsCount > 0) {
            val lastVisible = info.visibleItemsInfo.lastOrNull()?.index ?: 0
            val nearBottom = lastVisible >= info.totalItemsCount - 2
            if (nearBottom) {
                listState.animateScrollToItem(info.totalItemsCount - 1)
            }
        }
    }

    // Regenerate is offered on the last assistant bubble of an idle conversation.
    val canRegenerate = !state.generating && state.conversationId != null
    val lastAssistantId = state.messages.lastOrNull()?.takeIf { it.role == "assistant" }?.id

    LazyColumn(
        state = listState,
        modifier = modifier,
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        items(state.messages, key = { it.id }) { msg ->
            when {
                msg.role == "user" -> UserMessage(msg, actions)
                msg.stepId != null -> StepCard(
                    stepId = msg.stepId,
                    status = msg.stepStatus,
                    content = msg.content,
                    timestamp = msg.timestamp,
                    onCopy = { actions.onCopy(msg.content) },
                    showRegenerate = canRegenerate && msg.id == lastAssistantId,
                    onRegenerate = actions.onRegenerate
                )
                else -> AssistantMessage(
                    msg = msg,
                    actions = actions,
                    isSpeaking = msg.id == speakingMessageId,
                    showRegenerate = canRegenerate && msg.id == lastAssistantId
                )
            }
        }
        state.streaming?.let { stream ->
            item(key = "streaming-${stream.id}") {
                if (stream.stepId != null) {
                    StepCard(
                        stepId = stream.stepId,
                        status = "running",
                        content = stream.text,
                        timestamp = null,
                        onCopy = { actions.onCopy(stream.text) },
                        showRegenerate = false,
                        onRegenerate = actions.onRegenerate
                    )
                } else {
                    AssistantStreaming(text = stream.text)
                }
            }
        }
        if (state.generating && state.streaming == null) {
            item(key = "typing") {
                TypingBubble()
            }
        }
    }
}

// ---------------------------------------------------------------- user turn

@Composable
private fun UserMessage(msg: ChatViewModel.UiMessage, actions: MessageActions) {
    Column(
        Modifier
            .fillMaxWidth(),
        horizontalAlignment = Alignment.End
    ) {
        if (msg.attachments.isNotEmpty()) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                modifier = Modifier.padding(bottom = 6.dp)
            ) {
                msg.attachments.take(4).forEach { att -> AttachmentPreview(att) }
            }
        }
        if (msg.content.isNotBlank()) {
            Surface(
                color = MaterialTheme.colorScheme.primaryContainer,
                shape = RoundedCornerShape(
                    topStart = 18.dp,
                    topEnd = 18.dp,
                    bottomStart = 18.dp,
                    bottomEnd = 4.dp
                ),
                modifier = Modifier.widthIn(max = 340.dp)
            ) {
                Text(
                    text = msg.content,
                    modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp),
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onPrimaryContainer
                )
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                text = Utils.clockTime(msg.timestamp),
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.outline,
                modifier = Modifier.padding(top = 2.dp)
            )
            Spacer(Modifier.width(4.dp))
            MessageActionIcon(
                icon = Icons.Rounded.ContentCopy,
                description = "Copy message",
                onClick = { actions.onCopy(msg.content) }
            )
            MessageActionIcon(
                icon = Icons.Rounded.Edit,
                description = "Edit and resend",
                onClick = { actions.onEdit(msg) }
            )
            MessageActionIcon(
                icon = Icons.Rounded.Share,
                description = "Share message",
                onClick = { actions.onShare(msg.content) }
            )
        }
    }
}

@Composable
private fun AttachmentPreview(att: AttachmentEntity) {
    if (att.kind == "image") {
        val bitmap by produceState(initialValue = null as android.graphics.Bitmap?, key1 = att.localPath) {
            value = withContext(Dispatchers.IO) { Media.decodeBitmapScaled(att.localPath, 720) }
        }
        val bmp = bitmap
        if (bmp != null) {
            Image(
                bitmap = bmp.asImageBitmap(),
                contentDescription = att.name,
                modifier = Modifier
                    .size(92.dp)
                    .clip(RoundedCornerShape(12.dp)),
                contentScale = ContentScale.Crop
            )
        } else {
            AttachmentFallbackIcon()
        }
    } else {
        Surface(
            shape = RoundedCornerShape(12.dp),
            color = MaterialTheme.colorScheme.surfaceVariant
        ) {
            Row(
                Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    Icons.Rounded.Description,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.secondary
                )
                Spacer(Modifier.width(8.dp))
                Column {
                    Text(
                        text = att.name,
                        style = MaterialTheme.typography.labelMedium,
                        maxLines = 1,
                        color = MaterialTheme.colorScheme.onSurface
                    )
                    Text(
                        text = formatKb(att.sizeBytes),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }
            }
        }
    }
}

@Composable
private fun AttachmentFallbackIcon() {
    Box(
        Modifier
            .size(92.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(MaterialTheme.colorScheme.surfaceVariant),
        contentAlignment = Alignment.Center
    ) {
        Icon(
            Icons.Rounded.Image,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}

private fun formatKb(bytes: Long): String =
    if (bytes >= 1024) "${bytes / 1024} KB" else "$bytes B"

// ---------------------------------------------------------------- assistant

@Composable
private fun AssistantMessage(
    msg: ChatViewModel.UiMessage,
    actions: MessageActions,
    isSpeaking: Boolean,
    showRegenerate: Boolean
) {
    Column(Modifier.fillMaxWidth()) {
        AgentHeader(timestamp = Utils.clockTime(msg.timestamp))
        Spacer(Modifier.height(6.dp))
        if (msg.isError) {
            Surface(
                color = MaterialTheme.colorScheme.errorContainer,
                shape = RoundedCornerShape(12.dp),
                modifier = Modifier.fillMaxWidth()
            ) {
                Row(
                    Modifier.padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        Icons.Rounded.Error,
                        contentDescription = null,
                        tint = MaterialTheme.colorScheme.onErrorContainer
                    )
                    Spacer(Modifier.width(10.dp))
                    Text(
                        text = msg.content,
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onErrorContainer
                    )
                }
            }
        } else {
            MarkdownText(markdown = msg.content)
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            MessageActionIcon(
                icon = Icons.Rounded.ContentCopy,
                description = "Copy message",
                onClick = { actions.onCopy(msg.content) }
            )
            MessageActionIcon(
                icon = if (isSpeaking) Icons.Rounded.Stop else Icons.Rounded.VolumeUp,
                description = if (isSpeaking) "Stop reading" else "Read aloud",
                highlight = isSpeaking,
                onClick = { actions.onSpeak(msg.id, msg.content) }
            )
            MessageActionIcon(
                icon = Icons.Rounded.Share,
                description = "Share message",
                onClick = { actions.onShare(msg.content) }
            )
            if (showRegenerate) {
                MessageActionIcon(
                    icon = Icons.Rounded.Refresh,
                    description = "Regenerate",
                    onClick = actions.onRegenerate
                )
            }
        }
    }
}

@Composable
private fun AssistantStreaming(text: String) {
    Column(Modifier.fillMaxWidth()) {
        AgentHeader(timestamp = null)
        Spacer(Modifier.height(6.dp))
        if (text.isEmpty()) {
            TypingDots()
        } else {
            MarkdownText(markdown = text)
        }
    }
}

@Composable
private fun AgentHeader(timestamp: String?) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            modifier = Modifier
                .size(24.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(MaterialTheme.colorScheme.primaryContainer),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                Icons.Rounded.AutoAwesome,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                modifier = Modifier.size(14.dp)
            )
        }
        Spacer(Modifier.width(8.dp))
        Text(
            text = "AgentCode",
            style = MaterialTheme.typography.labelMedium,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        if (timestamp != null) {
            Spacer(Modifier.width(8.dp))
            Text(
                text = timestamp,
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.outline
            )
        }
    }
}

// ---------------------------------------------------------------- agent step

@Composable
private fun StepCard(
    stepId: String,
    status: String?,
    content: String,
    timestamp: Long?,
    onCopy: () -> Unit,
    showRegenerate: Boolean,
    onRegenerate: () -> Unit
) {
    val title = AppDefaults.stepTitle(stepId)
    var expanded by rememberSaveable {
        mutableStateOf(status == "running" || stepId == "implement" || stepId == "review")
    }

    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(14.dp),
        color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.6f),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant)
    ) {
        Column {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable { expanded = !expanded }
                    .padding(horizontal = 12.dp, vertical = 10.dp)
            ) {
                StepStatusIcon(status = status)
                Spacer(Modifier.width(8.dp))
                Text(
                    text = title,
                    style = MaterialTheme.typography.titleSmall,
                    fontWeight = FontWeight.SemiBold,
                    color = MaterialTheme.colorScheme.onSurface
                )
                Spacer(Modifier.weight(1f))
                if (showRegenerate) {
                    MessageActionIcon(
                        icon = Icons.Rounded.Refresh,
                        description = "Regenerate",
                        onClick = onRegenerate
                    )
                }
                if (timestamp != null) {
                    Text(
                        text = Utils.clockTime(timestamp),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.outline
                    )
                    Spacer(Modifier.width(8.dp))
                }
                Icon(
                    imageVector = if (expanded) Icons.Rounded.ExpandLess else Icons.Rounded.ExpandMore,
                    contentDescription = if (expanded) "Collapse" else "Expand",
                    tint = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            if (expanded) {
                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
                Column(Modifier.padding(12.dp)) {
                    if (content.isEmpty()) {
                        TypingDots()
                    } else {
                        MarkdownText(markdown = content)
                        Spacer(Modifier.height(6.dp))
                        Row {
                            MessageActionIcon(
                                icon = Icons.Rounded.ContentCopy,
                                description = "Copy step output",
                                onClick = onCopy
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun StepStatusIcon(status: String?) {
    when (status) {
        "running" -> CircularProgressIndicator(
            modifier = Modifier.size(16.dp),
            strokeWidth = 2.dp
        )
        "done" -> Icon(
            Icons.Rounded.CheckCircle,
            contentDescription = "Done",
            tint = Color(0xFF3BD68C)
        )
        "failed" -> Icon(
            Icons.Rounded.Error,
            contentDescription = "Failed",
            tint = MaterialTheme.colorScheme.error
        )
        "stopped" -> Icon(
            Icons.Rounded.Stop,
            contentDescription = "Stopped",
            tint = MaterialTheme.colorScheme.tertiary
        )
        else -> Icon(
            Icons.Rounded.Code,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.secondary
        )
    }
}

// ---------------------------------------------------------------- indicators

/** Small, subtle icon button used in per-message action rows. */
@Composable
private fun MessageActionIcon(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    description: String,
    onClick: () -> Unit,
    highlight: Boolean = false
) {
    IconButton(
        onClick = onClick,
        modifier = Modifier.size(28.dp)
    ) {
        Icon(
            imageVector = icon,
            contentDescription = description,
            tint = if (highlight) {
                MaterialTheme.colorScheme.primary
            } else {
                MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.75f)
            },
            modifier = Modifier.size(16.dp)
        )
    }
}

@Composable
private fun TypingBubble() {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            modifier = Modifier
                .size(24.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(MaterialTheme.colorScheme.primaryContainer),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                Icons.Rounded.AutoAwesome,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                modifier = Modifier.size(14.dp)
            )
        }
        Spacer(Modifier.width(10.dp))
        TypingDots()
    }
}

@Composable
private fun TypingDots() {
    val transition = rememberInfiniteTransition(label = "typing")
    val alpha by transition.animateFloat(
        initialValue = 0.2f,
        targetValue = 1f,
        animationSpec = androidx.compose.animation.core.infiniteRepeatable(
            animation = androidx.compose.animation.core.tween(durationMillis = 600),
            repeatMode = androidx.compose.animation.core.RepeatMode.Reverse
        ),
        label = "dotAlpha"
    )
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        repeat(3) {
            Box(
                Modifier
                    .size(6.dp)
                    .clip(CircleShape)
                    .background(MaterialTheme.colorScheme.primary.copy(alpha = alpha))
            )
        }
    }
}

// ---------------------------------------------------------------- empty state

@Composable
fun EmptyState(mode: String, onSuggestion: (String) -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Box(
            modifier = Modifier
                .size(72.dp)
                .clip(CircleShape)
                .background(MaterialTheme.colorScheme.primaryContainer),
            contentAlignment = Alignment.Center
        ) {
            Icon(
                Icons.Rounded.AutoAwesome,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onPrimaryContainer,
                modifier = Modifier.size(34.dp)
            )
        }
        Spacer(Modifier.height(14.dp))
        Text(
            text = "AgentCode",
            style = MaterialTheme.typography.headlineMedium,
            fontWeight = FontWeight.Bold
        )
        Spacer(Modifier.height(4.dp))
        Text(
            text = "Your AI coding agent on Android",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )
        Spacer(Modifier.height(6.dp))
        Text(
            text = if (mode == AppDefaults.MODE_AGENT) {
                "Agent mode: Analyze -> Plan -> Implement -> Review"
            } else {
                "Chat mode: streaming answers with syntax-highlighted code"
            },
            style = MaterialTheme.typography.labelMedium,
            color = MaterialTheme.colorScheme.tertiary
        )
        Spacer(Modifier.height(24.dp))
        Suggestions.forEach { suggestion ->
            SuggestionChip(text = suggestion, onClick = { onSuggestion(suggestion) })
            Spacer(Modifier.height(8.dp))
        }
    }
}

private val Suggestions = listOf(
    "Explain what this regex does: ^(?=.*[A-Z]).{8,}$",
    "Write a Kotlin extension that debounces clicks",
    "Debug: my RecyclerView scrolls slowly",
    "Plan a login screen with biometric auth"
)

@Composable
private fun SuggestionChip(text: String, onClick: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(18.dp),
        color = MaterialTheme.colorScheme.surfaceVariant,
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outlineVariant),
        onClick = onClick,
        modifier = Modifier.fillMaxWidth()
    ) {
        Text(
            text = text,
            modifier = Modifier.padding(horizontal = 14.dp, vertical = 11.dp),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurface
        )
    }
}

// ---------------------------------------------------------------- error banner

@Composable
fun ErrorBanner(
    error: String,
    needsKey: Boolean,
    onOpenSettings: () -> Unit,
    onDismiss: () -> Unit
) {
    Surface(
        color = MaterialTheme.colorScheme.errorContainer,
        shape = RoundedCornerShape(12.dp),
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 8.dp)
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            modifier = Modifier.padding(start = 12.dp, top = 6.dp, bottom = 6.dp, end = 4.dp)
        ) {
            Icon(
                Icons.Rounded.Error,
                contentDescription = null,
                tint = MaterialTheme.colorScheme.onErrorContainer
            )
            Spacer(Modifier.width(10.dp))
            Text(
                text = error,
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onErrorContainer,
                modifier = Modifier.weight(1f)
            )
            if (needsKey) {
                TextButton(onClick = onOpenSettings) {
                    Text(
                        text = "Open Settings",
                        color = MaterialTheme.colorScheme.onErrorContainer
                    )
                }
            }
            IconButton(onClick = onDismiss) {
                Icon(
                    Icons.Rounded.Close,
                    contentDescription = "Dismiss",
                    tint = MaterialTheme.colorScheme.onErrorContainer,
                    modifier = Modifier.size(18.dp)
                )
            }
        }
    }
}
