package com.agentcode.app.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import com.agentcode.app.md.MarkdownParser
import com.agentcode.app.md.MarkdownParser.MdBlock
import com.agentcode.app.md.MarkdownParser.MdSpan

/** Renders parsed Markdown with Material typography and app colors. */
@Composable
fun MarkdownText(markdown: String, modifier: Modifier = Modifier) {
    val blocks = remember(markdown) { MarkdownParser.parse(markdown) }
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        blocks.forEach { block ->
            RenderBlock(block)
        }
    }
}

@Composable
private fun RenderBlock(block: MdBlock) {
    when (block) {
        is MdBlock.Paragraph -> InlineText(
            spans = block.spans,
            style = MaterialTheme.typography.bodyMedium
        )

        is MdBlock.Heading -> InlineText(
            spans = block.spans,
            style = when (block.level) {
                1 -> MaterialTheme.typography.titleLarge
                2 -> MaterialTheme.typography.titleMedium
                3 -> MaterialTheme.typography.titleSmall
                else -> MaterialTheme.typography.bodyLarge
            },
            bold = true,
            modifier = Modifier.padding(top = 2.dp)
        )

        is MdBlock.Code -> CodeBlockView(lang = block.lang, code = block.code)

        is MdBlock.ListItem -> {
            val prefix = if (block.ordered) "${block.index}." else "•"
            Row(Modifier.padding(start = (block.indent * 14).dp)) {
                Text(
                    text = prefix,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.secondary,
                    modifier = Modifier.width(24.dp)
                )
                InlineText(
                    spans = block.spans,
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.weight(1f)
                )
            }
        }

        is MdBlock.Quote -> {
            Row(Modifier.height(IntrinsicSize.Min).fillMaxWidth()) {
                Box(
                    Modifier
                        .width(3.dp)
                        .fillMaxHeight()
                        .background(MaterialTheme.colorScheme.outline)
                )
                Spacer(Modifier.width(10.dp))
                InlineText(
                    spans = block.spans,
                    style = MaterialTheme.typography.bodyMedium.copy(fontStyle = FontStyle.Italic)
                )
            }
        }

        is MdBlock.Table -> TableText(header = block.header, rows = block.rows)

        MdBlock.HRule -> HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant)
    }
}

@Composable
private fun TableText(
    header: List<List<MdSpan>>,
    rows: List<List<List<MdSpan>>>
) {
    val columns = maxOf(header.size, rows.maxOfOrNull { it.size } ?: 0).coerceAtLeast(1)
    Column(
        Modifier
            .fillMaxWidth()
            .background(MaterialTheme.colorScheme.surfaceVariant)
            .padding(1.dp)
    ) {
        Row(
            Modifier
                .fillMaxWidth()
                .background(MaterialTheme.colorScheme.primaryContainer.copy(alpha = 0.35f))
        ) {
            header.forEach { cell ->
                Box(Modifier.weight(1f).padding(horizontal = 8.dp, vertical = 6.dp)) {
                    InlineText(spans = cell, style = MaterialTheme.typography.labelMedium, bold = true)
                }
            }
        }
        rows.forEach { row ->
            Row(Modifier.fillMaxWidth()) {
                repeat(columns) { idx ->
                    val cell = row.getOrNull(idx) ?: emptyList()
                    Box(Modifier.weight(1f).padding(horizontal = 8.dp, vertical = 6.dp)) {
                        InlineText(spans = cell, style = MaterialTheme.typography.labelMedium)
                    }
                }
            }
        }
    }
}

@Composable
private fun InlineText(
    spans: List<MdSpan>,
    style: androidx.compose.ui.text.TextStyle,
    bold: Boolean = false,
    modifier: Modifier = Modifier
) {
    val codeBg = MaterialTheme.colorScheme.surfaceVariant
    val codeFg = MaterialTheme.colorScheme.onSurface
    val linkColor = MaterialTheme.colorScheme.secondary
    val annotated = remember(spans, codeBg, codeFg, linkColor, style) {
        buildAnnotated(spans, codeBg, codeFg, linkColor)
    }
    Text(
        text = annotated,
        style = if (bold) style.copy(fontWeight = FontWeight.SemiBold) else style,
        modifier = modifier
    )
}

private fun buildAnnotated(
    spans: List<MdSpan>,
    codeBg: Color,
    codeFg: Color,
    linkColor: Color
): AnnotatedString = buildAnnotatedString {
    renderSpans(spans, codeBg, codeFg, linkColor)
}

private fun androidx.compose.ui.text.AnnotatedString.Builder.renderSpans(
    spans: List<MdSpan>,
    codeBg: Color,
    codeFg: Color,
    linkColor: Color
) {
    spans.forEach { span ->
        when (span) {
            is MdSpan.Text -> append(span.text)

            is MdSpan.Bold -> withStyle(SpanStyle(fontWeight = FontWeight.Bold)) {
                renderSpans(span.inner, codeBg, codeFg, linkColor)
            }

            is MdSpan.Italic -> withStyle(SpanStyle(fontStyle = FontStyle.Italic)) {
                renderSpans(span.inner, codeBg, codeFg, linkColor)
            }

            is MdSpan.Code -> withStyle(
                SpanStyle(
                    background = codeBg,
                    fontFamily = FontFamily.Monospace,
                    color = codeFg
                )
            ) {
                append(span.text)
            }

            is MdSpan.Link -> withStyle(
                SpanStyle(color = linkColor, textDecoration = TextDecoration.Underline)
            ) {
                append(span.label)
            }
        }
    }
}
