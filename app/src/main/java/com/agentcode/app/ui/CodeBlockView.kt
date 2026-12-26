package com.agentcode.app.ui

import android.webkit.WebView
import android.widget.Toast
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.PlayCircle
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import com.agentcode.app.md.CodeHighlighter

/** True when the block is plain HTML that can be rendered in the preview WebView. */
private fun isPreviewableHtml(lang: String?, code: String): Boolean {
    val l = lang?.trim()?.lowercase().orEmpty()
    if (l == "html" || l == "htm") return true
    if (l.isNotEmpty()) return false
    val c = code.trimStart()
    return c.startsWith("<!DOCTYPE", ignoreCase = true) || c.startsWith("<html", ignoreCase = true)
}

/** A code block with a language header, a copy button, an optional HTML preview button
 *  (rendered in an embedded WebView, Claude-artifact style) and syntax highlighting. */
@Composable
fun CodeBlockView(lang: String?, code: String) {
    val clipboardManager = LocalClipboardManager.current
    val context = LocalContext.current
    var showPreview by remember { mutableStateOf(false) }
    val previewable = isPreviewableHtml(lang, code)

    Surface(
        modifier = Modifier.fillMaxWidth(),
        shape = RoundedCornerShape(12.dp),
        color = Color(0xFF0A1020),
        border = BorderStroke(1.dp, Color(0xFF233046))
    ) {
        Column {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 12.dp, end = 4.dp, top = 2.dp, bottom = 2.dp)
            ) {
                Text(
                    text = (lang ?: "code").uppercase(),
                    style = MaterialTheme.typography.labelSmall,
                    color = Color(0xFF22D3EE),
                    fontFamily = FontFamily.Monospace,
                    modifier = Modifier.weight(1f)
                )
                if (previewable) {
                    IconButton(
                        onClick = { showPreview = true },
                        modifier = Modifier.size(32.dp)
                    ) {
                        Icon(
                            Icons.Rounded.PlayCircle,
                            contentDescription = "Preview HTML",
                            tint = Color(0xFF8FA3BF),
                            modifier = Modifier.size(16.dp)
                        )
                    }
                }
                IconButton(
                    onClick = {
                        clipboardManager.setText(AnnotatedString(code))
                        Toast.makeText(context, "Copied", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.size(32.dp)
                ) {
                    Icon(
                        Icons.Rounded.ContentCopy,
                        contentDescription = "Copy code",
                        tint = Color(0xFF8FA3BF),
                        modifier = Modifier.size(16.dp)
                    )
                }
            }
            androidx.compose.foundation.text.selection.SelectionContainer {
                Text(
                    text = remember(lang, code) { CodeHighlighter.highlight(code, lang) },
                    modifier = Modifier
                        .horizontalScroll(rememberScrollState())
                        .padding(12.dp),
                    style = TextStyle(
                        fontFamily = FontFamily.Monospace,
                        fontSize = 13.sp,
                        lineHeight = 19.sp,
                        color = Color(0xFFD7E1F1)
                    )
                )
            }
        }
    }

    if (showPreview) {
        HtmlPreviewDialog(code = code, onDismiss = { showPreview = false })
    }
}

/** Full-screen-ish dialog that runs the HTML snippet in a WebView with JavaScript on. */
@Composable
private fun HtmlPreviewDialog(code: String, onDismiss: () -> Unit) {
    Dialog(onDismissRequest = onDismiss) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = Color(0xFF0A1020),
            border = BorderStroke(1.dp, Color(0xFF233046)),
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(start = 16.dp, end = 4.dp, top = 4.dp, bottom = 2.dp)
                ) {
                    Text(
                        text = "HTML preview",
                        style = MaterialTheme.typography.titleSmall,
                        color = Color(0xFF22D3EE),
                        modifier = Modifier.weight(1f)
                    )
                    IconButton(onClick = onDismiss, modifier = Modifier.size(32.dp)) {
                        Icon(
                            Icons.Rounded.Close,
                            contentDescription = "Close preview",
                            tint = Color(0xFF8FA3BF),
                            modifier = Modifier.size(18.dp)
                        )
                    }
                }
                Spacer(Modifier.height(4.dp))
                AndroidView(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(420.dp)
                        .padding(bottom = 8.dp),
                    factory = { ctx ->
                        WebView(ctx).apply {
                            settings.javaScriptEnabled = true
                            settings.domStorageEnabled = true
                            setBackgroundColor(0xFF0A1020.toInt())
                            // Rendered once; the snippet is static for this composition.
                            loadDataWithBaseURL(null, code, "text/html", "UTF-8", null)
                        }
                    }
                )
            }
        }
    }
}
