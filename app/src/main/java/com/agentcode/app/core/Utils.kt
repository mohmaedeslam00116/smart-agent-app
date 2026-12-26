package com.agentcode.app.core

import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

object Utils {
    fun newId(): String = UUID.randomUUID().toString()

    /** Truncates keeping the head of the string. */
    fun headTruncate(s: String, max: Int): String =
        if (s.length <= max) s else s.take(max) + "\n…(truncated)"

    fun relativeTime(ts: Long): String {
        val diff = System.currentTimeMillis() - ts
        return when {
            diff < 60_000L -> "just now"
            diff < 3_600_000L -> "${diff / 60_000L}m ago"
            diff < 86_400_000L -> "${diff / 3_600_000L}h ago"
            diff < 7 * 86_400_000L -> "${diff / 86_400_000L}d ago"
            else -> SimpleDateFormat("MMM d, yyyy", Locale.ENGLISH).format(Date(ts))
        }
    }

    fun clockTime(ts: Long): String =
        SimpleDateFormat("HH:mm", Locale.ENGLISH).format(Date(ts))

    /** Short, pretty model label: "anthropic/claude-sonnet-4.5" -> "claude-sonnet-4.5". */
    fun modelLabel(model: String): String = model.substringAfterLast('/')
}
