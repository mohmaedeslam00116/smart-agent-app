package com.agentcode.app.md

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.withStyle
import java.util.regex.Pattern

/**
 * Lightweight regex-based syntax highlighter for the most common languages
 * found in AI answers. Renders into an [AnnotatedString] so Compose Text can
 * display it directly. Colors are fixed for the dark-only app palette.
 */
object CodeHighlighter {

    private val KEYWORD_COLOR = Color(0xFFC792EA)
    private val STRING_COLOR = Color(0xFF98C379)
    private val NUMBER_COLOR = Color(0xFFF78C6C)
    private val COMMENT_COLOR = Color(0xFF5F6B7A)
    private val ANNOTATION_COLOR = Color(0xFFE5C07B)
    private val TYPE_COLOR = Color(0xFF61AFEF)
    private val FUNCTION_COLOR = Color(0xFF56B6C2)

    private enum class Kind {
        COMMENT, STRING, NUMBER, KEYWORD, ANNOTATION, TYPE, FUNCTION, IDENTIFIER
    }

    private class Spec(
        val keywords: Set<String> = emptySet(),
        val lineCommentPrefixes: List<String> = emptyList(),
        /** Regex of a block comment (compiled with DOTALL), or null for languages without one. */
        val blockComment: String? = "/\\*.*?\\*/",
        val tripleString: Boolean = false,
        val doubleString: Boolean = true,
        val singleString: Boolean = true,
        val backtickString: Boolean = false,
        val annotations: Boolean = false
    )

    private class Rule(val pattern: Pattern, val kind: Kind, val keywords: Set<String>)

    private class Hit(val end: Int, val kind: Kind?)

    private class Span(val start: Int, val end: Int, val kind: Kind)

    // ------------------------------------------------------------------ languages

    private val KOTLIN = Spec(
        keywords = words(
            "fun val var if else when for while return class object interface data enum import " +
                "package suspend override init companion this super null true false is in as try " +
                "catch finally throw by lazy sealed internal private protected public abstract " +
                "open final const lateinit typealias external operator inline reified where field " +
                "constructor vararg out do break continue"
        ),
        lineCommentPrefixes = listOf("//"),
        tripleString = true,
        annotations = true
    )

    private val JAVA = Spec(
        keywords = words(
            "public private protected class interface extends implements static final void int " +
                "long double float boolean char byte short new return if else for while do switch " +
                "case break continue try catch finally throw throws import package this super null " +
                "true false abstract synchronized volatile transient enum record var instanceof " +
                "native strictfp default assert"
        ),
        lineCommentPrefixes = listOf("//"),
        annotations = true
    )

    private val PYTHON = Spec(
        keywords = words(
            "def return if elif else for while break continue pass import from as class try except " +
                "finally raise with lambda yield global nonlocal assert del None True False and or " +
                "not is in async await match case print self"
        ),
        lineCommentPrefixes = listOf("#"),
        blockComment = null,
        tripleString = true
    )

    private val TS = Spec(
        keywords = words(
            "function const let var return if else for while do switch case break continue new " +
                "typeof instanceof class extends super import export default from as async await " +
                "try catch finally throw yield null undefined true false this void delete interface " +
                "type enum implements private public protected readonly static abstract get set of"
        ),
        lineCommentPrefixes = listOf("//"),
        backtickString = true,
        annotations = true
    )

    private val CPP = Spec(
        keywords = words(
            "int char float double long short unsigned signed void struct union enum typedef static " +
                "const return if else for while do switch case break continue sizeof goto class " +
                "public private protected template namespace using new delete this null nullptr " +
                "true false bool auto constexpr virtual override explicit operator"
        ),
        lineCommentPrefixes = listOf("//")
    )

    private val CSHARP = Spec(
        keywords = words(
            "public private protected internal class interface struct enum record static const " +
                "readonly void int long double float bool char byte short new return if else for " +
                "foreach while do switch case break continue try catch finally throw using namespace " +
                "this base null true false var dynamic async await sealed partial override virtual " +
                "abstract get set in out ref is as"
        ),
        lineCommentPrefixes = listOf("//"),
        annotations = true
    )

    private val GO = Spec(
        keywords = words(
            "func package import var const type struct interface map chan go defer return if else " +
                "for range switch case default break continue fallthrough nil true false string int " +
                "int64 float64 bool byte rune make new append len cap error panic recover select"
        ),
        lineCommentPrefixes = listOf("//"),
        backtickString = true
    )

    private val RUST = Spec(
        keywords = words(
            "fn let mut const struct enum trait impl for if else match while loop return use mod " +
                "pub crate as dyn ref move where in true false None Some Ok Err self Self unsafe " +
                "async await type static extern"
        ),
        lineCommentPrefixes = listOf("//")
    )

    private val SWIFT = Spec(
        keywords = words(
            "func let var if else guard for while switch case default return class struct enum " +
                "protocol extension import public private internal fileprivate open final static " +
                "const override init deinit self super nil true false throws try catch defer lazy " +
                "weak where in as is some any"
        ),
        lineCommentPrefixes = listOf("//"),
        annotations = true
    )

    private val PHP = Spec(
        keywords = words(
            "function return if else elseif for foreach while do switch case default break continue " +
                "class interface extends implements public private protected static const new echo " +
                "print require include namespace use try catch finally throw null true false array " +
                "isset unset"
        ),
        lineCommentPrefixes = listOf("//"),
        annotations = true
    )

    private val RUBY = Spec(
        keywords = words(
            "def end if elsif else unless while until for do begin rescue ensure raise return yield " +
                "class module require attr_accessor nil true false self puts lambda proc case when " +
                "then break next"
        ),
        lineCommentPrefixes = listOf("#"),
        blockComment = null
    )

    private val SQL = Spec(
        keywords = words(
            "SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE CREATE TABLE ALTER DROP INDEX " +
                "JOIN LEFT RIGHT INNER OUTER ON AS AND OR NOT NULL IS LIKE IN BETWEEN GROUP ORDER " +
                "BY HAVING LIMIT OFFSET UNION ALL DISTINCT PRIMARY KEY FOREIGN REFERENCES DEFAULT " +
                "CHECK UNIQUE CASE WHEN THEN ELSE END COMMIT ROLLBACK GRANT REVOKE WITH"
        ),
        lineCommentPrefixes = listOf("--"),
        blockComment = null
    )

    private val BASH = Spec(
        keywords = words(
            "if then else elif fi for while do done case esac function return local export readonly " +
                "source echo cd ls cp mv rm mkdir grep sed awk cat exit set shift unset"
        ),
        lineCommentPrefixes = listOf("#"),
        blockComment = null,
        backtickString = true
    )

    private val JSON = Spec(
        lineCommentPrefixes = emptyList(),
        blockComment = null,
        singleString = false
    )

    private val YAML = Spec(
        lineCommentPrefixes = listOf("#"),
        blockComment = null,
        singleString = true
    )

    private val XML = Spec(
        lineCommentPrefixes = emptyList(),
        blockComment = "<!--[\\s\\S]*?-->",
        singleString = false,
        doubleString = true
    )

    private val CSS = Spec(
        keywords = words("important media keyframes import supports root"),
        lineCommentPrefixes = emptyList(),
        singleString = true
    )

    private val DART = Spec(
        keywords = words(
            "class interface extends implements mixin abstract final const static void var late " +
                "return if else for while do switch case break continue try catch finally throw " +
                "rethrow import export library part of async await yield null true false this " +
                "super new is as get set required factory enum typedef external covariant"
        ),
        lineCommentPrefixes = listOf("//"),
        annotations = true
    )

    private val PLAIN = Spec(
        lineCommentPrefixes = emptyList(),
        blockComment = null,
        singleString = false
    )

    private fun words(csv: String): Set<String> =
        csv.trim().split(Regex("\\s+")).filter { it.isNotEmpty() }.toSet()

    private val LANGUAGE_MAP: Map<String, Spec> = mapOf(
        "kotlin" to KOTLIN, "kt" to KOTLIN, "kts" to KOTLIN,
        "java" to JAVA,
        "python" to PYTHON, "py" to PYTHON,
        "javascript" to TS, "js" to TS, "jsx" to TS, "typescript" to TS, "ts" to TS, "tsx" to TS, "mjs" to TS,
        "c" to CPP, "h" to CPP, "cpp" to CPP, "cc" to CPP, "cxx" to CPP, "hpp" to CPP, "c++" to CPP,
        "csharp" to CSHARP, "cs" to CSHARP, "c#" to CSHARP,
        "go" to GO, "golang" to GO,
        "rust" to RUST, "rs" to RUST,
        "swift" to SWIFT,
        "php" to PHP,
        "ruby" to RUBY, "rb" to RUBY,
        "sql" to SQL, "mysql" to SQL, "postgres" to SQL, "postgresql" to SQL, "plsql" to SQL,
        "bash" to BASH, "sh" to BASH, "shell" to BASH, "zsh" to BASH, "console" to BASH, "terminal" to BASH,
        "json" to JSON, "jsonc" to JSON,
        "yaml" to YAML, "yml" to YAML,
        "xml" to XML, "html" to XML, "htm" to XML, "svg" to XML, "vue" to XML, "jsp" to XML,
        "css" to CSS, "scss" to CSS,
        "dart" to DART, "flutter" to DART,
        "gradle" to PLAIN, "toml" to PLAIN, "ini" to PLAIN, "md" to PLAIN, "markdown" to PLAIN,
        "text" to PLAIN, "txt" to PLAIN
    )

    // ------------------------------------------------------------------ engine

    private val ruleCache = HashMap<Spec, List<Rule>>()

    fun highlight(code: String, langTag: String?): AnnotatedString {
        val spec = specFor(langTag)
        val rules = rulesFor(spec)
        val spans = ArrayList<Span>()

        var i = 0
        val n = code.length
        while (i < n) {
            val hit = matchAt(code, i, rules)
            if (hit != null) {
                if (hit.kind != null) {
                    spans += Span(i, hit.end, hit.kind)
                }
                i = hit.end
            } else {
                i++
            }
        }

        return buildAnnotatedString {
            var pos = 0
            for (span in spans) {
                if (span.start > pos) {
                    append(code.substring(pos, span.start))
                }
                val end = span.end.coerceAtMost(code.length)
                if (end > span.start) {
                    withStyle(styleFor(span.kind)) {
                        append(code.substring(span.start, end))
                    }
                }
                pos = maxOf(pos, end)
            }
            if (pos < code.length) {
                append(code.substring(pos))
            }
        }
    }

    private fun matchAt(code: String, i: Int, rules: List<Rule>): Hit? {
        for (rule in rules) {
            val matcher = rule.pattern.matcher(code)
            matcher.region(i, code.length)
            if (matcher.lookingAt() && matcher.end() > i) {
                val end = matcher.end()
                if (rule.kind == Kind.IDENTIFIER) {
                    val word = code.substring(i, end)
                    val kind: Kind? = when {
                        rule.keywords.contains(word) -> Kind.KEYWORD
                        end < code.length && code[end] == '(' -> Kind.FUNCTION
                        word[0].isUpperCase() -> Kind.TYPE
                        else -> null
                    }
                    return Hit(end, kind)
                }
                return Hit(end, rule.kind)
            }
        }
        return null
    }

    private fun specFor(langTag: String?): Spec {
        val key = (langTag ?: "").trim().lowercase()
        return LANGUAGE_MAP[key] ?: PLAIN
    }

    private fun rulesFor(spec: Spec): List<Rule> =
        ruleCache.getOrPut(spec) { buildRules(spec) }

    private fun buildRules(spec: Spec): List<Rule> = buildList {
        spec.blockComment?.let {
            add(Rule(Pattern.compile(it, Pattern.DOTALL), Kind.COMMENT, spec.keywords))
        }
        spec.lineCommentPrefixes.forEach { prefix ->
            add(Rule(Pattern.compile(Pattern.quote(prefix) + "[^\\n]*"), Kind.COMMENT, spec.keywords))
        }
        if (spec.tripleString) {
            add(Rule(Pattern.compile("\"\"\"[\\s\\S]*?\"\"\"|'''[\\s\\S]*?'''"), Kind.STRING, spec.keywords))
        }
        if (spec.doubleString) {
            add(Rule(Pattern.compile("\"(?:\\\\.|[^\"\\\\\\n])*\""), Kind.STRING, spec.keywords))
        }
        if (spec.backtickString) {
            add(Rule(Pattern.compile("`(?:\\\\.|[^`\\\\])*`"), Kind.STRING, spec.keywords))
        }
        if (spec.singleString) {
            add(Rule(Pattern.compile("'(?:\\\\.|[^'\\\\\\n])*'"), Kind.STRING, spec.keywords))
        }
        if (spec.annotations) {
            add(Rule(Pattern.compile("@[A-Za-z_][A-Za-z0-9_]*"), Kind.ANNOTATION, spec.keywords))
        }
        add(
            Rule(
                Pattern.compile("\\b(?:0[xX][0-9a-fA-F_]+|\\d[\\d_]*(?:\\.[\\d_]+)?(?:[eE][+-]?\\d+)?)\\b"),
                Kind.NUMBER,
                spec.keywords
            )
        )
        add(Rule(Pattern.compile("[A-Za-z_\$][A-Za-z0-9_\$]*"), Kind.IDENTIFIER, spec.keywords))
    }

    private fun styleFor(kind: Kind): SpanStyle = when (kind) {
        Kind.COMMENT -> SpanStyle(color = COMMENT_COLOR, fontStyle = FontStyle.Italic)
        Kind.STRING -> SpanStyle(color = STRING_COLOR)
        Kind.NUMBER -> SpanStyle(color = NUMBER_COLOR)
        Kind.KEYWORD -> SpanStyle(color = KEYWORD_COLOR)
        Kind.ANNOTATION -> SpanStyle(color = ANNOTATION_COLOR)
        Kind.TYPE -> SpanStyle(color = TYPE_COLOR)
        Kind.FUNCTION -> SpanStyle(color = FUNCTION_COLOR)
        Kind.IDENTIFIER -> SpanStyle(color = Color.Unspecified)
    }.let { style ->
        if (style.color == Color.Unspecified) {
            SpanStyle(fontFamily = FontFamily.Monospace)
        } else {
            style.copy(fontFamily = FontFamily.Monospace)
        }
    }
}
