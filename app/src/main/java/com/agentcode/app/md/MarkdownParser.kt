package com.agentcode.app.md

/**
 * A small, dependency-free Markdown parser tailored for LLM output:
 * headings, paragraphs, ordered and unordered lists (with nesting depth),
 * block quotes, fenced code blocks, horizontal rules and GFM tables.
 */
object MarkdownParser {

    // ------------------------------------------------------------------ model

    sealed class MdBlock {
        data class Paragraph(val spans: List<MdSpan>) : MdBlock()
        data class Heading(val level: Int, val spans: List<MdSpan>) : MdBlock()
        data class Code(val lang: String?, val code: String) : MdBlock()
        data class ListItem(
            val indent: Int,
            val ordered: Boolean,
            val index: Int,
            val spans: List<MdSpan>
        ) : MdBlock()

        data class Quote(val spans: List<MdSpan>) : MdBlock()
        data class Table(
            val header: List<List<MdSpan>>,
            val rows: List<List<List<MdSpan>>>
        ) : MdBlock()

        object HRule : MdBlock()
    }

    sealed class MdSpan {
        data class Text(val text: String) : MdSpan()
        data class Bold(val inner: List<MdSpan>) : MdSpan()
        data class Italic(val inner: List<MdSpan>) : MdSpan()
        data class Code(val text: String) : MdSpan()
        data class Link(val label: String, val url: String) : MdSpan()
    }

    // ------------------------------------------------------------------ parse

    fun parse(source: String): List<MdBlock> {
        val lines = source.replace("\r\n", "\n").replace("\r", "\n").split("\n")
        val blocks = ArrayList<MdBlock>()
        var i = 0
        while (i < lines.size) {
            val raw = lines[i]
            val line = raw.trim()

            when {
                line.isEmpty() -> i++

                line.startsWith("```") || line.startsWith("~~~") -> {
                    val fence = line.take(3)
                    val lang = line.substring(3).trim().take(24).ifEmpty { null }
                    i++
                    val sb = StringBuilder()
                    while (i < lines.size) {
                        val cur = lines[i].trim()
                        if (cur.startsWith(fence) && cur.length <= 3) {
                            i++
                            break
                        }
                        sb.appendLine(lines[i])
                        i++
                    }
                    blocks += MdBlock.Code(lang, sb.toString().trimEnd())
                }

                line.startsWith("#") -> {
                    val level = line.takeWhile { it == '#' }.length.coerceAtMost(4)
                    val text = line.trimStart('#').trim()
                    if (text.isNotEmpty()) {
                        blocks += MdBlock.Heading(level, parseInline(text))
                    }
                    i++
                }

                line == "---" || line == "***" || line == "___" -> {
                    blocks += MdBlock.HRule
                    i++
                }

                line.startsWith(">") -> {
                    val sb = StringBuilder()
                    while (i < lines.size && lines[i].trimStart().startsWith(">")) {
                        val content = lines[i].trimStart().removePrefix(">").trim()
                        if (content.isNotEmpty()) sb.append(content).append(' ')
                        i++
                    }
                    blocks += MdBlock.Quote(parseInline(sb.toString().trim()))
                }

                line.contains("|") && i + 1 < lines.size && isTableDivider(lines[i + 1].trim()) -> {
                    val header = splitRow(line).map { parseInline(it) }
                    i += 2
                    val rows = ArrayList<List<List<MdSpan>>>()
                    while (i < lines.size) {
                        val t = lines[i].trim()
                        if (t.isEmpty() || !t.contains("|")) break
                        rows += splitRow(t).map { parseInline(it) }
                        i++
                    }
                    blocks += MdBlock.Table(header, rows)
                }

                bulletPrefix(line) != null -> {
                    while (i < lines.size) {
                        val cur = lines[i]
                        val t = cur.trim()
                        val prefix = bulletPrefix(t)
                        if (prefix != null) {
                            val indent = leadingSpaces(cur) / 2
                            blocks += MdBlock.ListItem(
                                indent = indent,
                                ordered = false,
                                index = 0,
                                spans = parseInline(t.substring(prefix.length).trim())
                            )
                            i++
                        } else if (t.isEmpty()) {
                            if (i + 1 < lines.size &&
                                (bulletPrefix(lines[i + 1].trim()) != null || orderedPrefix(lines[i + 1].trim()) != null)
                            ) {
                                i++
                            } else {
                                break
                            }
                        } else {
                            // Never treat another list item of a different type as continuation.
                            if (bulletPrefix(t) != null || orderedPrefix(t) != null) break
                            val last = blocks.lastOrNull()
                            if (last is MdBlock.ListItem) {
                                blocks[blocks.size - 1] = last.copy(spans = appendText(last.spans, " $t"))
                                i++
                            } else {
                                break
                            }
                        }
                    }
                }

                orderedPrefix(line) != null -> {
                    while (i < lines.size) {
                        val cur = lines[i]
                        val t = cur.trim()
                        val prefix = orderedPrefix(t)
                        if (prefix != null) {
                            val idx = prefix.trim().trimEnd('.', ')').toIntOrNull() ?: 0
                            val indent = leadingSpaces(cur) / 2
                            blocks += MdBlock.ListItem(
                                indent = indent,
                                ordered = true,
                                index = idx,
                                spans = parseInline(t.substring(prefix.length).trim())
                            )
                            i++
                        } else if (t.isEmpty()) {
                            if (i + 1 < lines.size &&
                                (bulletPrefix(lines[i + 1].trim()) != null || orderedPrefix(lines[i + 1].trim()) != null)
                            ) {
                                i++
                            } else {
                                break
                            }
                        } else {
                            // Never treat another list item of a different type as continuation.
                            if (bulletPrefix(t) != null || orderedPrefix(t) != null) break
                            val last = blocks.lastOrNull()
                            if (last is MdBlock.ListItem) {
                                blocks[blocks.size - 1] = last.copy(spans = appendText(last.spans, " $t"))
                                i++
                            } else {
                                break
                            }
                        }
                    }
                }

                else -> {
                    val sb = StringBuilder(line)
                    i++
                    while (i < lines.size) {
                        val t = lines[i].trim()
                        if (t.isEmpty()) break
                        if (t.startsWith("```") || t.startsWith("~~~") || t.startsWith("#") ||
                            t.startsWith(">") || bulletPrefix(t) != null || orderedPrefix(t) != null ||
                            t == "---" || t == "***"
                        ) break
                        if (t.contains("|") && i + 1 < lines.size && isTableDivider(lines[i + 1].trim())) break
                        sb.append(' ').append(t)
                        i++
                    }
                    blocks += MdBlock.Paragraph(parseInline(sb.toString()))
                }
            }
        }
        return blocks
    }

    // ------------------------------------------------------------------ inline

    fun parseInline(src: String): List<MdSpan> {
        val out = ArrayList<MdSpan>()
        val plain = StringBuilder()
        var i = 0

        fun flush() {
            if (plain.isNotEmpty()) {
                out += MdSpan.Text(plain.toString())
                plain.clear()
            }
        }

        while (i < src.length) {
            val c = src[i]
            when {
                src.startsWith("**", i) || src.startsWith("__", i) -> {
                    val marker = src.substring(i, i + 2)
                    val end = src.indexOf(marker, i + 2)
                    if (end == -1) {
                        plain.append(c)
                        i++
                    } else {
                        flush()
                        out += MdSpan.Bold(parseInline(src.substring(i + 2, end)))
                        i = end + 2
                    }
                }

                c == '`' -> {
                    val end = src.indexOf('`', i + 1)
                    if (end == -1) {
                        plain.append(c)
                        i++
                    } else {
                        flush()
                        out += MdSpan.Code(src.substring(i + 1, end))
                        i = end + 1
                    }
                }

                c == '*' -> {
                    val end = src.indexOf('*', i + 1)
                    if (end == -1 || end == i + 1) {
                        plain.append(c)
                        i++
                    } else {
                        flush()
                        out += MdSpan.Italic(parseInline(src.substring(i + 1, end)))
                        i = end + 1
                    }
                }

                c == '_' && isWordEdge(src, i) -> {
                    val end = src.indexOf('_', i + 1)
                    if (end == -1 || end == i + 1) {
                        plain.append(c)
                        i++
                    } else {
                        flush()
                        out += MdSpan.Italic(parseInline(src.substring(i + 1, end)))
                        i = end + 1
                    }
                }

                c == '[' -> {
                    val close = src.indexOf(']', i + 1)
                    if (close != -1 && close > i + 1 && close + 1 < src.length && src[close + 1] == '(') {
                        val endParen = src.indexOf(')', close + 2)
                        if (endParen != -1) {
                            flush()
                            out += MdSpan.Link(
                                label = src.substring(i + 1, close),
                                url = src.substring(close + 2, endParen)
                            )
                            i = endParen + 1
                        } else {
                            plain.append(c)
                            i++
                        }
                    } else {
                        plain.append(c)
                        i++
                    }
                }

                else -> {
                    plain.append(c)
                    i++
                }
            }
        }
        flush()
        return out
    }

    // ------------------------------------------------------------------ helpers

    private fun bulletPrefix(t: String): String? = when {
        t.startsWith("- ") -> "- "
        t.startsWith("* ") -> "* "
        t.startsWith("+ ") -> "+ "
        else -> null
    }

    private val orderedRegex = Regex("^\\d+[.)] ")

    private fun orderedPrefix(t: String): String? = orderedRegex.find(t)?.value

    private fun leadingSpaces(s: String): Int =
        s.takeWhile { it == ' ' || it == '\t' }.length

    private fun isWordEdge(src: String, i: Int): Boolean {
        val beforeOk = i == 0 || src[i - 1].isWhitespace() || !src[i - 1].isLetterOrDigit()
        val afterOk = i + 1 < src.length && !src[i + 1].isWhitespace()
        return beforeOk && afterOk
    }

    private fun appendText(spans: List<MdSpan>, extra: String): List<MdSpan> {
        if (spans.isEmpty()) return listOf(MdSpan.Text(extra.trim()))
        val last = spans.last()
        if (last is MdSpan.Text) {
            return spans.dropLast(1) + listOf(MdSpan.Text(last.text + extra))
        }
        return spans + listOf(MdSpan.Text(extra.trim()))
    }

    private fun splitRow(row: String): List<String> {
        if (!row.contains("|")) return listOf(row.trim())
        var t = row.trim()
        if (t.startsWith("|")) t = t.substring(1)
        if (t.endsWith("|")) t = t.substring(0, t.length - 1)
        return t.split("|").map { it.trim() }
    }

    private val dividerCell = Regex("^:?-{3,}:?$")

    private fun isTableDivider(s: String): Boolean {
        if (!s.contains("-") || !s.contains("|")) return false
        val cells = splitRow(s)
        return cells.isNotEmpty() && cells.all { dividerCell.matches(it) }
    }
}
