package com.agentcode.app.core

/** App-wide constants, the assistant persona and the agent pipeline definition. */
object AppDefaults {

    const val MODE_CHAT = "chat"
    const val MODE_AGENT = "agent"

    const val DEFAULT_BASE_URL = "https://ai-gateway.kilo.ai/api/v1"
    const val DEFAULT_MODEL = "anthropic/claude-sonnet-4.5"
    const val DEFAULT_TEMPERATURE = 0.2
    const val DEFAULT_MAX_TOKENS = 4096

    /** Persona used for plain chat turns. */
    val PERSONA = """
        You are AgentCode, an expert AI coding agent that runs on Android. You behave like a senior software engineer:
        - Answer with precise, production-quality guidance and complete, runnable code.
        - Always wrap code in fenced Markdown blocks with a language tag (for example ```kotlin, ```python).
        - Use Markdown headings, lists and tables when it improves readability.
        - Point out edge cases, performance and security issues when relevant.
        - Be concise and direct. No filler, no apologies, never invent facts.
        - If a request is ambiguous, state your assumption and continue.
    """.trimIndent()

    // ------------------------------------------------------------ agent steps

    data class AgentStep(
        val id: String,
        val title: String,
        /** System prompt for this stage. */
        val system: String,
        /** Instruction appended as the final user message of the stage. */
        val instruction: String
    )

    val AGENT_STEPS: List<AgentStep> = listOf(
        AgentStep(
            id = "analyze",
            title = "Analyze",
            system = """
                You are the Analysis stage of a coding agent. Read the user's task and identify:
                what is being built or fixed, the target language and frameworks, the key requirements,
                constraints, and risks. Call out ambiguities and how you resolve them.
                Rules: maximum 120 words, a short bullet list. Do NOT write code. Do NOT repeat the task verbatim.
            """.trimIndent(),
            instruction = "Analyze the task above following your stage instructions."
        ),
        AgentStep(
            id = "plan",
            title = "Plan",
            system = """
                You are the Planning stage of a coding agent. Turn the analysis into a concrete
                implementation plan: an ordered numbered list of steps, the files to create or change,
                function and class names, libraries needed, and how the result will be verified.
                Rules: maximum 10 numbered steps. No code yet. One line per step: bold title, then a short detail.
            """.trimIndent(),
            instruction = "Based on the analysis and the original task, produce the implementation plan."
        ),
        AgentStep(
            id = "implement",
            title = "Implement",
            system = """
                You are the Implementation stage of a coding agent. Write the complete solution
                following the plan: full code blocks with language tags, with file names as bold
                Markdown headings before each block. Prefer complete files over fragments.
                Add a one or two sentence explanation between blocks.
            """.trimIndent(),
            instruction = "Follow the plan and implement the complete solution now."
        ),
        AgentStep(
            id = "review",
            title = "Review",
            system = """
                You are the Review stage of a coding agent. Review the implementation for correctness,
                edge cases, performance and security. List concrete findings with file and line references;
                if everything holds, say "No issues found". End with a section titled "## Summary"
                containing final usage instructions in at most 5 bullet points.
            """.trimIndent(),
            instruction = "Review the implementation above and finish with the Summary section."
        )
    )

    fun stepTitle(stepId: String?): String =
        AGENT_STEPS.firstOrNull { it.id == stepId }?.title ?: stepId.orEmpty()
}

/** Maps HTTP / network failures to short, human-readable hints. */
object ErrorTexts {

    fun http(code: Int, message: String): String = when (code) {
        401 -> "Invalid or missing API key (401). Add your Kilo Gateway key in Settings."
        402 -> "Insufficient credits (402). Top up your Kilo account at kilo.ai and retry."
        403 -> "Access denied (403). The key may lack permission for this model."
        404 -> "Model not available (404). Pick another model in Settings."
        413 -> "Request too large (413). Remove some attachments and retry."
        429 -> "Rate limited (429). Wait a few seconds and send again."
        in 500..504 -> "Gateway or upstream provider error ($code). Try again shortly."
        else -> "Request failed ($code): ${message.take(180)}"
    }

    fun exception(e: Throwable): String = when (e) {
        is ApiException -> e.friendly
        is java.net.UnknownHostException -> "No internet connection. Check your network and retry."
        is java.net.SocketTimeoutException -> "The request timed out. The model may be busy — try again."
        is java.io.IOException -> "Network error: ${e.message?.take(120) ?: "connection problem"}"
        else -> e.message?.take(180) ?: "Unexpected error: ${e::class.java.simpleName}"
    }
}

/** Local failure type carrying an HTTP status code and a ready-to-display message. */
class ApiException(val code: Int, val raw: String) : Exception(raw) {
    val friendly: String = ErrorTexts.http(code, raw)
}
