package com.wakil.agent

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.systemBars
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

object C {
    val Bg = Color(0xFF0B0F14)
    val Surface = Color(0xFF131A22)
    val Surface2 = Color(0xFF1A232E)
    val Border = Color(0xFF26313D)
    val Text = Color(0xFFE6EDF3)
    val Muted = Color(0xFF8B98A5)
    val Accent = Color(0xFFA3E635)
    val AccentDark = Color(0xFF1A2E05)
    val Cyan = Color(0xFF22D3EE)
    val Red = Color(0xFFF87171)
    val Amber = Color(0xFFFBBF24)
}

enum class Screen { Home, Workspace, Settings, Editor }
enum class Tab(val label: String) { Agent("الوكيل"), Files("الملفات"), Changes("التغييرات"), GitHub("GitHub") }

data class PendingChange(
    val path: String,
    val kind: String, // write | edit | delete
    val oldContent: String?,
    val newContent: String?
)

class AppState(val store: Store) {
    lateinit var scope: CoroutineScope

    var screen by mutableStateOf(Screen.Home)
    var tab by mutableStateOf(Tab.Agent)
    var projects by mutableStateOf(store.listProjects())
    var current by mutableStateOf<ProjectMeta?>(null)
    val messages = mutableStateListOf<ChatMessage>()
    val tasks = mutableStateListOf<Pair<String, Boolean>>()
    var files by mutableStateOf<List<ProjectFile>>(emptyList())
    var running by mutableStateOf(false)
    var streaming by mutableStateOf("")
    var statusLine by mutableStateOf("")
    var mode by mutableStateOf(store.getSetting("mode", "ask"))
    var providerId by mutableStateOf(store.getSetting("provider", "kilo"))
    var pending by mutableStateOf<List<PendingChange>>(emptyList())
    val pendingDecisions = mutableStateListOf<Boolean?>()
    private var approvalDeferred: CompletableDeferred<List<Boolean>>? = null
    private var runJob: Job? = null

    var editingPath by mutableStateOf<String?>(null)
    var editingContent by mutableStateOf("")

    var ghBusy by mutableStateOf(false)
    var ghStatus by mutableStateOf("")
    var ghRun by mutableStateOf<GhRun?>(null)
    var ghArtifacts by mutableStateOf<List<GhArtifact>>(emptyList())
    var downloadedApk by mutableStateOf<File?>(null)

    fun provider(): Provider = Providers.byId(providerId)
    fun modelFor(p: Provider): String =
        store.getSetting("model_${p.id}", p.defaultModel).ifBlank { p.defaultModel }
    fun baseUrlFor(p: Provider): String =
        store.getSetting("base_${p.id}", p.baseUrl).ifBlank { p.baseUrl }
    fun apiKeyFor(p: Provider): String = store.getSecret("key_${p.id}")

    fun refreshProjects() { projects = store.listProjects() }

    fun openProject(meta: ProjectMeta) {
        if (running) return
        current = meta
        val (msgs, t) = store.loadChat(meta.id)
        messages.clear(); messages.addAll(msgs)
        tasks.clear(); tasks.addAll(t)
        refreshFiles()
        tab = Tab.Agent
        screen = Screen.Workspace
        ghStatus = ""
        ghRun = null
        ghArtifacts = emptyList()
        downloadedApk = null
    }

    fun refreshFiles() {
        val meta = current ?: return
        files = store.listFiles(meta.id)
    }

    fun persistChat() {
        val meta = current ?: return
        store.saveChat(meta.id, messages.toList(), tasks.toList())
        store.saveMeta(meta)
    }

    fun addMessage(role: String, text: String) {
        if (text.isBlank()) return
        messages.add(ChatMessage(role, text))
        persistChat()
    }

    fun updateMode(m: String) {
        mode = m
        store.putSetting("mode", m)
    }

    fun updateProvider(id: String) {
        providerId = id
        store.putSetting("provider", id)
    }

    // ---------- approval ----------
    private suspend fun requestApproval(changes: List<PendingChange>): List<Boolean> {
        pending = changes
        pendingDecisions.clear()
        repeat(changes.size) { pendingDecisions.add(null) }
        statusLine = "بانتظار اعتمادك على ${changes.size} تغيير…"
        val deferred = CompletableDeferred<List<Boolean>>()
        approvalDeferred = deferred
        try {
            return deferred.await()
        } finally {
            pending = emptyList()
            pendingDecisions.clear()
            approvalDeferred = null
        }
    }

    fun decide(index: Int, ok: Boolean) {
        if (index in pendingDecisions.indices) pendingDecisions[index] = ok
        if (pendingDecisions.all { it != null }) {
            approvalDeferred?.complete(pendingDecisions.map { it == true })
        }
    }

    fun decideAll(ok: Boolean) {
        approvalDeferred?.complete(List(pending.size) { ok })
    }

    fun stopRun() {
        Llm.cancelCurrent()
        approvalDeferred?.complete(List(pending.size) { false })
        runJob?.cancel()
    }

    // ---------- agent ----------
    private fun projectContext(meta: ProjectMeta): String {
        val all = store.listFiles(meta.id)
        val sb = StringBuilder()
        sb.append("\n\nPROJECT FILE TREE (${all.size} files):\n")
        all.forEach { sb.append("- ${it.path} (${it.size} bytes)\n") }
        var budget = 45_000
        val omitted = mutableListOf<String>()
        sb.append("\nFILE CONTENTS:\n")
        for (pf in all) {
            if (!pf.isText || pf.size > 20_000) {
                if (pf.isText) omitted.add(pf.path)
                continue
            }
            val content = store.readFile(meta.id, pf.path) ?: continue
            if (content.length > budget) {
                omitted.add(pf.path)
                continue
            }
            budget -= content.length
            sb.append("\n--- ${pf.path} ---\n").append(content).append("\n")
        }
        if (omitted.isNotEmpty()) {
            sb.append("\n(Not included due to size, READ if needed: ${omitted.joinToString(", ")})\n")
        }
        return sb.toString()
    }

    private fun cleanPreview(raw: String): String {
        val cleaned = raw.takeLast(4000).lines()
            .filter { !it.trim().startsWith("<<<") }
            .joinToString("\n")
            .trim()
        return if (cleaned.length > 1600) "…" + cleaned.takeLast(1600) else cleaned
    }

    fun startRun(prompt: String) {
        val meta = current ?: return
        if (running || prompt.isBlank()) return
        val p = provider()
        val model = modelFor(p)
        val baseUrl = baseUrlFor(p)
        val apiKey = apiKeyFor(p)
        if (model.isBlank() || !(baseUrl.startsWith("https://") || baseUrl.startsWith("http://"))) {
            addMessage("assistant", "⚠️ اختر المزود والنموذج أولًا من الإعدادات.")
            return
        }
        if (p.needsKey && apiKey.isBlank()) {
            addMessage(
                "assistant",
                "⚠️ مزود ${p.name} يحتاج مفتاح API مجاني. أضفه من الإعدادات، أو بدّل إلى Kilo للبدء بدون مفتاح."
            )
            return
        }
        addMessage("user", prompt)
        running = true
        streaming = ""
        runJob = scope.launch {
            try {
                runLoop(meta, p, baseUrl, apiKey, model, prompt)
            } catch (e: CancellationException) {
                addMessage("tool", "⏹ تم إيقاف الوكيل.")
            } catch (e: Exception) {
                addMessage("assistant", "⚠️ ${e.message ?: "حدث خطأ غير متوقع."}")
            } finally {
                running = false
                streaming = ""
                statusLine = ""
                refreshFiles()
                persistChat()
                refreshProjects()
            }
        }
    }

    private suspend fun runLoop(
        meta: ProjectMeta, p: Provider, baseUrl: String,
        apiKey: String, model: String, prompt: String
    ) {
        val system = Protocol.systemPrompt(meta.template, meta.name) +
            "\n\nMODE: " + when (mode) {
                "plan" -> "PLAN ONLY. Do not write files. Send PLAN, TASKS and MESSAGE, then DONE."
                else -> "IMPLEMENT. Plan briefly, then write the files."
            } +
            withContext(Dispatchers.IO) { projectContext(meta) }

        val history = messages
            .filter { it.role == "user" || it.role == "assistant" }
            .dropLast(1)
            .takeLast(10)
            .map { LlmMessage(it.role, it.text.take(3000)) }

        val convo = mutableListOf<LlmMessage>()
        convo.add(LlmMessage("system", system))
        convo.addAll(history)
        convo.add(LlmMessage("user", prompt))

        var checkpointMade = false
        var planOnlyCount = 0

        for (step in 1..15) {
            statusLine = "الوكيل يعمل… خطوة $step (${p.name} / $model)"
            streaming = ""
            val raw = try {
                var lastPreviewAt = 0L
                Llm.chat(p, baseUrl, apiKey, model, convo) { acc ->
                    val now = System.currentTimeMillis()
                    if (now - lastPreviewAt > 120) {
                        lastPreviewAt = now
                        streaming = cleanPreview(acc)
                    }
                }
            } catch (e: ApiException) {
                addMessage("assistant", "⚠️ ${e.arabic()}")
                return
            }
            streaming = ""
            val actions = Protocol.parse(raw)
            val results = mutableListOf<String>()
            var finished = false
            var acted = false
            val changes = mutableListOf<PendingChange>()

            for (action in actions) {
                when (action) {
                    is AgentAction.Plan -> addMessage("plan", action.text)
                    is AgentAction.Tasks -> {
                        tasks.clear(); tasks.addAll(action.items); persistChat()
                    }
                    is AgentAction.Message -> addMessage("assistant", action.text)
                    is AgentAction.Done -> {
                        if (action.summary.isNotBlank()) addMessage("assistant", "✅ ${action.summary}")
                        finished = true
                    }
                    is AgentAction.Read -> {
                        val content = withContext(Dispatchers.IO) { store.readFile(meta.id, action.path) }
                        addMessage("tool", "👀 قرأ ${action.path}")
                        results.add(
                            if (content == null) "READ ${action.path}: NOT FOUND or too large/binary."
                            else "READ ${action.path}:\n${content.take(16000)}"
                        )
                        acted = true
                    }
                    is AgentAction.Write -> {
                        val old = withContext(Dispatchers.IO) { store.readFile(meta.id, action.path) }
                        if (old == action.content) {
                            results.add("FILE ${action.path}: unchanged, skipped.")
                        } else {
                            changes.add(PendingChange(action.path, "write", old, action.content))
                        }
                    }
                    is AgentAction.Edit -> {
                        val old = withContext(Dispatchers.IO) { store.readFile(meta.id, action.path) }
                        when {
                            old == null -> results.add("EDIT ${action.path}: file not found.")
                            !old.contains(action.old) ->
                                results.add("EDIT ${action.path}: OLD text not found. READ the file and retry with exact text, or rewrite the whole file with FILE.")
                            old.indexOf(action.old) != old.lastIndexOf(action.old) ->
                                results.add("EDIT ${action.path}: OLD text appears more than once. Include more context or rewrite the whole file.")
                            else -> changes.add(
                                PendingChange(action.path, "edit", old, old.replace(action.old, action.new))
                            )
                        }
                    }
                    is AgentAction.Delete -> {
                        val old = withContext(Dispatchers.IO) { store.readFile(meta.id, action.path) }
                        if (old == null) results.add("DELETE ${action.path}: not found.")
                        else changes.add(PendingChange(action.path, "delete", old, null))
                    }
                }
            }

            if (changes.isNotEmpty()) {
                acted = true
                if (mode == "plan") {
                    results.add("PLAN MODE: file writes are blocked by the app. Send only PLAN/TASKS/MESSAGE then DONE.")
                    addMessage("tool", "📋 وضع التخطيط: تم حظر ${changes.size} تغيير ملف.")
                } else {
                    if (!checkpointMade) {
                        withContext(Dispatchers.IO) { store.makeCheckpoint(meta.id) }
                        checkpointMade = true
                        addMessage("tool", "🛟 تم حفظ نقطة استعادة قبل التعديل.")
                    }
                    val decisions = if (mode == "ask") requestApproval(changes)
                    else List(changes.size) { true }
                    changes.forEachIndexed { i, change ->
                        if (decisions.getOrElse(i) { false }) {
                            val ok = withContext(Dispatchers.IO) {
                                if (change.kind == "delete") store.deleteFile(meta.id, change.path)
                                else store.writeFile(meta.id, change.path, change.newContent ?: "")
                            }
                            if (ok) {
                                val verb = when {
                                    change.kind == "delete" -> "🗑 حذف"
                                    change.oldContent == null -> "✨ أنشأ"
                                    else -> "✏️ عدّل"
                                }
                                addMessage("tool", "$verb ${change.path}")
                                results.add("${change.kind.uppercase()} ${change.path}: applied.")
                            } else {
                                results.add("${change.kind.uppercase()} ${change.path}: FAILED (unsafe path or too large). Use a relative path inside the project.")
                            }
                        } else {
                            addMessage("tool", "🚫 رفضت تغيير ${change.path}")
                            results.add("${change.kind.uppercase()} ${change.path}: REJECTED by user. Do not retry it; adapt or finish.")
                        }
                    }
                    refreshFiles()
                }
            }

            if (finished) return
            if (!acted) {
                val hasPlan = actions.any { it is AgentAction.Plan }
                if (hasPlan && mode != "plan" && planOnlyCount < 2) {
                    planOnlyCount++
                    convo.add(LlmMessage("assistant", raw.take(8000)))
                    convo.add(
                        LlmMessage(
                            "user",
                            "TOOL RESULTS: plan received. Now implement it: write the files with FILE blocks, update TASKS, then DONE."
                        )
                    )
                    continue
                }
                return
            }
            convo.add(LlmMessage("assistant", raw.take(12000)))
            convo.add(
                LlmMessage(
                    "user",
                    "TOOL RESULTS:\n" + results.joinToString("\n\n").take(30000) +
                        "\n\nContinue: implement remaining tasks, update TASKS, and send DONE when everything requested works. Do not repeat applied changes."
                )
            )
        }
        addMessage("assistant", "⚠️ وصل الوكيل لحد الخطوات (15). اكتب «أكمل» ليتابع من حيث توقف.")
    }
}

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val store = Store(applicationContext)
        setContent {
            MaterialTheme(
                colorScheme = darkColorScheme(
                    primary = C.Accent, onPrimary = C.AccentDark,
                    background = C.Bg, onBackground = C.Text,
                    surface = C.Surface, onSurface = C.Text,
                    surfaceVariant = C.Surface2, onSurfaceVariant = C.Muted,
                    outline = C.Border, error = C.Red
                )
            ) {
                CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
                    Surface(
                        modifier = Modifier.fillMaxSize()
                            .windowInsetsPadding(WindowInsets.systemBars),
                        color = C.Bg
                    ) {
                        WakilApp(store)
                    }
                }
            }
        }
    }
}

@Composable
fun WakilApp(store: Store) {
    val context = LocalContext.current
    val state = remember { AppState(store) }
    state.scope = rememberCoroutineScope()

    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri: Uri? ->
        if (uri != null) {
            state.scope.launch {
                val meta = withContext(Dispatchers.IO) {
                    try {
                        context.contentResolver.openInputStream(uri)?.use { input ->
                            store.importZip(input, "مشروع مستورد")
                        }
                    } catch (e: Exception) {
                        null
                    }
                }
                if (meta != null) {
                    state.refreshProjects()
                    state.openProject(meta)
                } else {
                    state.statusLine = "فشل استيراد ZIP (ملف غير صالح أو كبير جدًا)."
                }
            }
        }
    }

    fun exportZip() {
        val meta = state.current ?: return
        state.scope.launch {
            val zip = withContext(Dispatchers.IO) { store.exportZip(meta.id, meta.name) }
            val uri = FileProvider.getUriForFile(context, context.packageName + ".fileprovider", zip)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "application/zip"
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(Intent.createChooser(intent, "تصدير المشروع ZIP"))
        }
    }

    BackHandler(enabled = state.screen != Screen.Home) {
        state.screen = when (state.screen) {
            Screen.Editor -> Screen.Workspace
            else -> Screen.Home
        }
        state.refreshProjects()
    }

    when (state.screen) {
        Screen.Home -> HomeScreen(
            state = state,
            onImport = { importLauncher.launch(arrayOf("application/zip", "application/octet-stream")) }
        )
        Screen.Settings -> SettingsScreen(state)
        Screen.Workspace -> WorkspaceScreen(state, onExportZip = { exportZip() })
        Screen.Editor -> EditorScreen(state)
    }
}

// ---------- shared UI ----------

@Composable
fun ChipButton(label: String, selected: Boolean, onClick: () -> Unit) {
    Box(
        modifier = Modifier
            .background(if (selected) C.Accent else C.Surface2, RoundedCornerShape(50))
            .border(1.dp, if (selected) C.Accent else C.Border, RoundedCornerShape(50))
            .clickable { onClick() }
            .padding(horizontal = 14.dp, vertical = 8.dp)
    ) {
        Text(
            label,
            color = if (selected) C.AccentDark else C.Text,
            fontSize = 13.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal
        )
    }
}

@Composable
fun SectionCard(modifier: Modifier = Modifier, content: @Composable () -> Unit) {
    Card(
        modifier = modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = C.Surface),
        shape = RoundedCornerShape(16.dp)
    ) {
        Column(modifier = Modifier.padding(14.dp)) { content() }
    }
}

@Composable
fun DiffView(oldContent: String?, newContent: String?, maxHeight: Int = 260) {
    val lines = remember(oldContent, newContent) { lineDiff(oldContent, newContent) }
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(max = maxHeight.dp)
                .background(Color(0xFF0D1117), RoundedCornerShape(10.dp))
                .border(1.dp, C.Border, RoundedCornerShape(10.dp))
                .verticalScroll(rememberScrollState())
                .horizontalScroll(rememberScrollState())
                .padding(10.dp)
        ) {
            lines.take(300).forEach { line ->
                val color = when {
                    line.startsWith("+") -> Color(0xFF7EE787)
                    line.startsWith("-") -> Color(0xFFFF7B72)
                    else -> C.Muted
                }
                Text(
                    line.ifEmpty { " " },
                    color = color,
                    fontFamily = FontFamily.Monospace,
                    fontSize = 11.sp,
                    maxLines = 1
                )
            }
            if (lines.size > 300) {
                Text("… ${lines.size - 300} سطر آخر", color = C.Muted, fontSize = 11.sp)
            }
        }
    }
}

fun fmtDate(ts: Long): String =
    SimpleDateFormat("d MMM، HH:mm", Locale("ar")).format(Date(ts))

fun fmtSize(bytes: Long): String = when {
    bytes < 1024 -> "$bytes B"
    bytes < 1024 * 1024 -> "${bytes / 1024} KB"
    else -> String.format(Locale.US, "%.1f MB", bytes / 1024.0 / 1024.0)
}

// ---------- home ----------

@Composable
fun HomeScreen(state: AppState, onImport: () -> Unit) {
    var showNew by remember { mutableStateOf(false) }
    var deleteTarget by remember { mutableStateOf<ProjectMeta?>(null) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding()
            .padding(18.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(modifier = Modifier.weight(1f)) {
                Text("وكيل 🤖", fontSize = 30.sp, fontWeight = FontWeight.Bold, color = C.Text)
                Text(
                    "وكيل برمجة على هاتفك: صِف التطبيق، فيبنيه ملفًا ملفًا",
                    color = C.Muted, fontSize = 13.sp
                )
            }
            TextButton(onClick = { state.screen = Screen.Settings }) {
                Text("⚙️ الإعدادات", color = C.Accent)
            }
        }
        Spacer(Modifier.height(10.dp))
        Row(
            modifier = Modifier.horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            ChipButton("المزود: ${state.provider().name}", true) { state.screen = Screen.Settings }
            ChipButton("النموذج: ${state.modelFor(state.provider())}", false) {
                state.screen = Screen.Settings
            }
        }
        if (state.statusLine.isNotBlank()) {
            Spacer(Modifier.height(8.dp))
            Text(state.statusLine, color = C.Amber, fontSize = 13.sp)
        }
        Spacer(Modifier.height(16.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Button(
                onClick = { showNew = true },
                colors = ButtonDefaults.buttonColors(containerColor = C.Accent, contentColor = C.AccentDark),
                modifier = Modifier.weight(1f)
            ) { Text("＋ مشروع جديد", fontWeight = FontWeight.Bold) }
            OutlinedButton(onClick = onImport, modifier = Modifier.weight(1f)) {
                Text("استيراد ZIP", color = C.Text)
            }
        }
        Spacer(Modifier.height(16.dp))
        Text("مشاريعي", fontWeight = FontWeight.Bold, color = C.Text, fontSize = 17.sp)
        Spacer(Modifier.height(8.dp))
        if (state.projects.isEmpty()) {
            SectionCard {
                Text("لا مشاريع بعد.", color = C.Text, fontWeight = FontWeight.Bold)
                Text(
                    "أنشئ مشروع Flutter أو Kotlin، ثم اكتب للوكيل مثلًا: «اصنع تطبيق مهام عربي مع حفظ محلي وبحث». " +
                        "يمكنك البدء فورًا بمزود Kilo بدون مفتاح، أو إضافة مفتاح Gemini المجاني من الإعدادات لجودة أفضل.",
                    color = C.Muted, fontSize = 13.sp
                )
            }
        } else {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                items(state.projects, key = { it.id }) { meta ->
                    Card(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { state.openProject(meta) },
                        colors = CardDefaults.cardColors(containerColor = C.Surface),
                        shape = RoundedCornerShape(16.dp)
                    ) {
                        Row(
                            modifier = Modifier.padding(14.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(
                                    meta.name, color = C.Text, fontWeight = FontWeight.Bold,
                                    fontSize = 16.sp, maxLines = 1, overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    "${Templates.nameOf(meta.template)} • آخر تعديل ${fmtDate(meta.updated)}",
                                    color = C.Muted, fontSize = 12.sp
                                )
                                if (meta.githubRepo.isNotBlank()) {
                                    Text(
                                        "GitHub: ${meta.githubOwner}/${meta.githubRepo}",
                                        color = C.Cyan, fontSize = 12.sp
                                    )
                                }
                            }
                            TextButton(
                                onClick = { deleteTarget = meta },
                                enabled = !state.running
                            ) {
                                Text("🗑", color = C.Red)
                            }
                        }
                    }
                }
            }
        }
    }

    if (showNew) {
        var name by remember { mutableStateOf("") }
        var template by remember { mutableStateOf("flutter") }
        AlertDialog(
            onDismissRequest = { showNew = false },
            containerColor = C.Surface,
            title = { Text("مشروع جديد", color = C.Text) },
            text = {
                Column(
                    modifier = Modifier.verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    OutlinedTextField(
                        value = name, onValueChange = { name = it },
                        label = { Text("اسم المشروع") }, singleLine = true,
                        modifier = Modifier.fillMaxWidth()
                    )
                    Templates.list.forEach { (id, label) ->
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { template = id }
                                .padding(vertical = 2.dp)
                        ) {
                            RadioButton(selected = template == id, onClick = { template = id })
                            Text(label, color = C.Text, fontSize = 14.sp)
                        }
                    }
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        val meta = state.store.createProject(
                            name.ifBlank { "مشروعي الجديد" }, template
                        )
                        showNew = false
                        state.refreshProjects()
                        state.openProject(meta)
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Accent, contentColor = C.AccentDark
                    )
                ) { Text("إنشاء وفتح", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                TextButton(onClick = { showNew = false }) { Text("إلغاء", color = C.Muted) }
            }
        )
    }

    deleteTarget?.let { meta ->
        AlertDialog(
            onDismissRequest = { deleteTarget = null },
            containerColor = C.Surface,
            title = { Text("حذف المشروع؟", color = C.Text) },
            text = { Text("سيُحذف «${meta.name}» وكل ملفاته من الهاتف نهائيًا.", color = C.Muted) },
            confirmButton = {
                Button(
                    onClick = {
                        state.store.deleteProject(meta.id)
                        deleteTarget = null
                        state.refreshProjects()
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = C.Red, contentColor = Color.White)
                ) { Text("حذف") }
            },
            dismissButton = {
                TextButton(onClick = { deleteTarget = null }) { Text("إلغاء", color = C.Muted) }
            }
        )
    }
}

// ---------- settings ----------

@Composable
fun SettingsScreen(state: AppState) {
    val context = LocalContext.current
    val p = state.provider()
    var model by remember(p.id) { mutableStateOf(state.modelFor(p)) }
    var baseUrl by remember(p.id) { mutableStateOf(state.baseUrlFor(p)) }
    var apiKey by remember(p.id) { mutableStateOf(state.apiKeyFor(p)) }
    var ghToken by remember { mutableStateOf(state.store.getSecret("github_pat")) }
    var busy by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf("") }
    var modelChoices by remember { mutableStateOf<List<String>>(emptyList()) }

    fun saveProvider() {
        state.store.putSetting("model_${p.id}", model.trim())
        state.store.putSetting("base_${p.id}", baseUrl.trim())
        state.store.putSecret("key_${p.id}", apiKey.trim())
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding()
            .verticalScroll(rememberScrollState())
            .padding(18.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            TextButton(onClick = {
                state.screen = if (state.current != null) Screen.Workspace else Screen.Home
            }) { Text("→ رجوع", color = C.Accent) }
            Text("الإعدادات والمزودون", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = C.Text)
        }

        Text("مزود النموذج", fontWeight = FontWeight.Bold, color = C.Text)
        Providers.list.forEach { prov ->
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable {
                        saveProvider()
                        state.updateProvider(prov.id)
                        notice = ""
                    }
                    .border(
                        1.dp,
                        if (prov.id == p.id) C.Accent else C.Border,
                        RoundedCornerShape(14.dp)
                    ),
                colors = CardDefaults.cardColors(containerColor = C.Surface),
                shape = RoundedCornerShape(14.dp)
            ) {
                Row(
                    modifier = Modifier.padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    RadioButton(
                        selected = prov.id == p.id,
                        onClick = { saveProvider(); state.updateProvider(prov.id) }
                    )
                    Column(modifier = Modifier.weight(1f)) {
                        Text(prov.name, color = C.Text, fontWeight = FontWeight.Bold, fontSize = 14.sp)
                        Text(prov.note, color = C.Muted, fontSize = 12.sp)
                    }
                }
            }
        }

        SectionCard {
            Text("إعدادات ${p.name}", fontWeight = FontWeight.Bold, color = C.Text)
            Spacer(Modifier.height(8.dp))
            OutlinedTextField(
                value = model, onValueChange = { model = it },
                label = { Text("النموذج") }, singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(Modifier.height(8.dp))
            OutlinedTextField(
                value = baseUrl, onValueChange = { baseUrl = it },
                label = { Text("العنوان الأساسي Base URL") }, singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            if (p.needsKey) {
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(
                    value = apiKey, onValueChange = { apiKey = it },
                    label = { Text("مفتاح API (يُحفظ مشفرًا على الهاتف)") },
                    singleLine = true,
                    visualTransformation = PasswordVisualTransformation(),
                    modifier = Modifier.fillMaxWidth()
                )
                if (p.keyUrl.isNotBlank()) {
                    TextButton(onClick = {
                        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(p.keyUrl)))
                    }) { Text("احصل على مفتاح مجاني من هنا ↗", color = C.Cyan) }
                }
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(
                    onClick = { saveProvider(); notice = "تم الحفظ ✅" },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Accent, contentColor = C.AccentDark
                    )
                ) { Text("حفظ", fontWeight = FontWeight.Bold) }
                OutlinedButton(
                    enabled = !busy,
                    onClick = {
                        saveProvider()
                        busy = true
                        notice = "جارٍ جلب النماذج…"
                        state.scope.launch {
                            try {
                                modelChoices = Llm.listModels(p, baseUrl.trim(), apiKey.trim())
                                notice = if (modelChoices.isEmpty()) "المزود لم يرجع نماذج."
                                else "اختر نموذجًا من القائمة."
                            } catch (e: ApiException) {
                                notice = "⚠️ ${e.arabic()}"
                            } catch (e: Exception) {
                                notice = "⚠️ ${e.message}"
                            } finally {
                                busy = false
                            }
                        }
                    }
                ) { Text("جلب النماذج", color = C.Text) }
                OutlinedButton(
                    enabled = !busy,
                    onClick = {
                        saveProvider()
                        busy = true
                        notice = "جارٍ اختبار الاتصال…"
                        state.scope.launch {
                            try {
                                val reply = Llm.chat(
                                    p, baseUrl.trim(), apiKey.trim(), model.trim(),
                                    listOf(LlmMessage("user", "Reply with exactly: OK"))
                                ) { }
                                notice = "الاتصال يعمل ✅ رد النموذج: ${reply.take(80)}"
                            } catch (e: ApiException) {
                                notice = "⚠️ ${e.arabic()}"
                            } catch (e: Exception) {
                                notice = "⚠️ ${e.message}"
                            } finally {
                                busy = false
                            }
                        }
                    }
                ) { Text("اختبار", color = C.Text) }
            }
            if (busy) {
                Spacer(Modifier.height(8.dp))
                CircularProgressIndicator(color = C.Accent, modifier = Modifier.size(22.dp))
            }
            if (notice.isNotBlank()) {
                Spacer(Modifier.height(8.dp))
                Text(notice, color = C.Amber, fontSize = 13.sp)
            }
        }

        SectionCard {
            Text("GitHub", fontWeight = FontWeight.Bold, color = C.Text)
            Text(
                "أنشئ Fine-grained Personal Access Token بصلاحيات: Contents وWorkflows وActions وPull requests (قراءة وكتابة)، " +
                    "وRepository creation إن أردت إنشاء مستودعات من التطبيق. يُحفظ التوكن مشفرًا على الهاتف فقط.",
                color = C.Muted, fontSize = 12.sp
            )
            Spacer(Modifier.height(8.dp))
            OutlinedTextField(
                value = ghToken, onValueChange = { ghToken = it },
                label = { Text("GitHub Token (PAT)") },
                singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                modifier = Modifier.fillMaxWidth()
            )
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(
                    onClick = {
                        state.store.putSecret("github_pat", ghToken.trim())
                        notice = "تم حفظ توكن GitHub ✅"
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Accent, contentColor = C.AccentDark
                    )
                ) { Text("حفظ التوكن", fontWeight = FontWeight.Bold) }
                OutlinedButton(
                    enabled = !busy && ghToken.isNotBlank(),
                    onClick = {
                        state.store.putSecret("github_pat", ghToken.trim())
                        busy = true
                        notice = "جارٍ التحقق من GitHub…"
                        state.scope.launch {
                            try {
                                val login = GitHub(ghToken.trim()).validateUser()
                                state.store.putSetting("gh_owner", login)
                                notice = "GitHub متصل ✅ الحساب: $login"
                            } catch (e: ApiException) {
                                notice = "⚠️ ${e.arabic()}"
                            } catch (e: Exception) {
                                notice = "⚠️ ${e.message}"
                            } finally {
                                busy = false
                            }
                        }
                    }
                ) { Text("تحقق", color = C.Text) }
                TextButton(onClick = {
                    context.startActivity(
                        Intent(
                            Intent.ACTION_VIEW,
                            Uri.parse("https://github.com/settings/personal-access-tokens/new")
                        )
                    )
                }) { Text("إنشاء توكن ↗", color = C.Cyan) }
            }
        }

        SectionCard {
            Text("الخصوصية", fontWeight = FontWeight.Bold, color = C.Text)
            Text(
                "الكود الذي ترسله للوكيل يغادر هاتفك إلى مزود النموذج الذي اخترته، وعند الدفع إلى GitHub أيضًا. " +
                    "الخطط المجانية لبعض المزودين (مثل Gemini وKilo) قد تستخدم البيانات لتحسين منتجاتهم أو التدريب، " +
                    "والمستودع العام على GitHub يعني كودًا علنيًا. المفاتيح محفوظة مشفرة بـ Android Keystore ولا تُضمَّن في أي مشروع.",
                color = C.Muted, fontSize = 12.sp
            )
        }
        Spacer(Modifier.height(24.dp))
    }

    if (modelChoices.isNotEmpty()) {
        AlertDialog(
            onDismissRequest = { modelChoices = emptyList() },
            containerColor = C.Surface,
            title = { Text("اختر نموذجًا (${modelChoices.size})", color = C.Text) },
            text = {
                LazyColumn(modifier = Modifier.heightIn(max = 420.dp)) {
                    items(modelChoices) { m ->
                        Text(
                            m,
                            color = if (m == model) C.Accent else C.Text,
                            fontFamily = FontFamily.Monospace,
                            fontSize = 13.sp,
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    model = m
                                    state.store.putSetting("model_${p.id}", m)
                                    modelChoices = emptyList()
                                    notice = "تم اختيار النموذج: $m"
                                }
                                .padding(vertical = 8.dp)
                        )
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { modelChoices = emptyList() }) {
                    Text("إغلاق", color = C.Muted)
                }
            }
        )
    }
}
