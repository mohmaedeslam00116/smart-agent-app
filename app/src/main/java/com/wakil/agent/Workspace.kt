package com.wakil.agent

import android.content.Intent
import android.net.Uri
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
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.zip.ZipInputStream

@Composable
fun WorkspaceScreen(state: AppState, onExportZip: () -> Unit) {
    val meta = state.current
    if (meta == null) {
        state.screen = Screen.Home
        return
    }
    Column(modifier = Modifier.fillMaxSize().imePadding()) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            TextButton(onClick = {
                state.persistChat()
                state.refreshProjects()
                state.screen = Screen.Home
            }) { Text("→ مشاريعي", color = C.Accent) }
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    meta.name, color = C.Text, fontWeight = FontWeight.Bold, fontSize = 17.sp,
                    maxLines = 1, overflow = TextOverflow.Ellipsis
                )
                Text(
                    "${Templates.nameOf(meta.template)} • ${state.files.size} ملف",
                    color = C.Muted, fontSize = 11.sp
                )
            }
            TextButton(onClick = onExportZip) { Text("ZIP ⤓", color = C.Cyan) }
            TextButton(onClick = { state.screen = Screen.Settings }) { Text("⚙️", color = C.Text) }
        }
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState())
                .padding(horizontal = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Tab.values().forEach { tab ->
                val badge = if (tab == Tab.Changes && state.pending.isNotEmpty())
                    " (${state.pending.size})" else ""
                ChipButton(tab.label + badge, state.tab == tab) { state.tab = tab }
            }
        }
        Spacer(Modifier.height(8.dp))
        HorizontalDivider(color = C.Border)
        Box(modifier = Modifier.weight(1f)) {
            when (state.tab) {
                Tab.Agent -> AgentTab(state)
                Tab.Files -> FilesTab(state)
                Tab.Changes -> ChangesTab(state)
                Tab.GitHub -> GitHubTab(state)
            }
        }
    }
}

// ---------- pending approvals ----------

@Composable
fun PendingCards(state: AppState) {
    if (state.pending.isEmpty()) return
    SectionCard {
        Text(
            "⏳ تغييرات بانتظار اعتمادك (${state.pending.size})",
            color = C.Amber, fontWeight = FontWeight.Bold
        )
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Button(
                onClick = { state.decideAll(true) },
                colors = ButtonDefaults.buttonColors(
                    containerColor = C.Accent, contentColor = C.AccentDark
                )
            ) { Text("اعتماد الكل", fontWeight = FontWeight.Bold) }
            OutlinedButton(onClick = { state.decideAll(false) }) {
                Text("رفض الكل", color = C.Red)
            }
        }
        Spacer(Modifier.height(10.dp))
        state.pending.forEachIndexed { index, change ->
            val decision = state.pendingDecisions.getOrNull(index)
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(C.Surface2, RoundedCornerShape(12.dp))
                    .border(1.dp, C.Border, RoundedCornerShape(12.dp))
                    .padding(10.dp)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        when (change.kind) {
                            "delete" -> "🗑 حذف"
                            else -> if (change.oldContent == null) "✨ ملف جديد" else "✏️ تعديل"
                        },
                        color = C.Text, fontWeight = FontWeight.Bold, fontSize = 13.sp
                    )
                    Spacer(Modifier.width(8.dp))
                    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                        Text(
                            change.path, color = C.Cyan, fontFamily = FontFamily.Monospace,
                            fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f)
                        )
                    }
                }
                Spacer(Modifier.height(6.dp))
                DiffView(change.oldContent, change.newContent, maxHeight = 200)
                Spacer(Modifier.height(6.dp))
                if (decision == null) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(
                            onClick = { state.decide(index, true) },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = C.Accent, contentColor = C.AccentDark
                            )
                        ) { Text("اعتماد") }
                        OutlinedButton(onClick = { state.decide(index, false) }) {
                            Text("رفض", color = C.Red)
                        }
                    }
                } else {
                    Text(
                        if (decision) "✅ معتمد" else "🚫 مرفوض",
                        color = if (decision) C.Accent else C.Red, fontSize = 13.sp
                    )
                }
            }
            Spacer(Modifier.height(10.dp))
        }
    }
}

// ---------- agent tab ----------

@Composable
fun AgentTab(state: AppState) {
    var prompt by remember { mutableStateOf("") }
    val listState = rememberLazyListState()

    LaunchedEffect(state.messages.size, state.streaming.length, state.pending.size) {
        var total = 2 + state.messages.size // top + bottom spacers
        if (state.tasks.isNotEmpty()) total++
        if (state.messages.isEmpty() && !state.running) total++
        if (state.pending.isNotEmpty()) total++
        if (state.running) total++
        if (total > 0) listState.animateScrollToItem(total - 1)
    }

    Column(modifier = Modifier.fillMaxSize()) {
        LazyColumn(
            state = listState,
            modifier = Modifier.weight(1f).fillMaxWidth().padding(horizontal = 14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp)
        ) {
            item { Spacer(Modifier.height(6.dp)) }

            if (state.tasks.isNotEmpty()) {
                item {
                    SectionCard {
                        Text("📋 المهام", color = C.Text, fontWeight = FontWeight.Bold)
                        Spacer(Modifier.height(6.dp))
                        state.tasks.forEach { (text, done) ->
                            Text(
                                (if (done) "✅ " else "⬜ ") + text,
                                color = if (done) C.Muted else C.Text, fontSize = 13.sp
                            )
                        }
                    }
                }
            }

            if (state.messages.isEmpty() && !state.running) {
                item {
                    SectionCard {
                        Text("صِف ما تريد بناءه 👇", color = C.Text, fontWeight = FontWeight.Bold)
                        Text(
                            "الوكيل سيخطط، ثم ينشئ الملفات، ويريك كل تغيير قبل اعتماده (في وضع «اعتماد»). " +
                                "بعد الانتهاء: صدّر ZIP أو ادفع إلى GitHub من تبويب GitHub لبناء APK.",
                            color = C.Muted, fontSize = 13.sp
                        )
                        Spacer(Modifier.height(10.dp))
                        val suggestions = listOf(
                            "اصنع تطبيق مهام عربي كامل: إضافة وحذف وإكمال وبحث وحفظ محلي",
                            "اصنع تطبيق ملاحظات مع ألوان وبحث وحفظ محلي",
                            "اصنع آلة حاسبة عصرية مع سجل عمليات",
                            "حوّل هذا المشروع إلى تطبيق مصروفات مع رسم بياني شهري"
                        )
                        suggestions.forEach { s ->
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(vertical = 3.dp)
                                    .background(C.Surface2, RoundedCornerShape(12.dp))
                                    .border(1.dp, C.Border, RoundedCornerShape(12.dp))
                                    .clickable { prompt = s }
                                    .padding(10.dp)
                            ) { Text(s, color = C.Text, fontSize = 13.sp) }
                        }
                    }
                }
            }

            items(state.messages) { msg -> MessageBubble(msg) }

            if (state.pending.isNotEmpty()) {
                item { PendingCards(state) }
            }

            if (state.running) {
                item {
                    SectionCard {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            CircularProgressIndicator(color = C.Accent, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(10.dp))
                            Text(
                                state.statusLine.ifBlank { "الوكيل يعمل…" },
                                color = C.Muted, fontSize = 13.sp
                            )
                        }
                        if (state.streaming.isNotBlank()) {
                            Spacer(Modifier.height(8.dp))
                            Text(state.streaming, color = C.Text, fontSize = 13.sp)
                        }
                    }
                }
            }
            item { Spacer(Modifier.height(6.dp)) }
        }

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(C.Surface)
                .padding(horizontal = 12.dp, vertical = 8.dp)
        ) {
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                ChipButton("📋 تخطيط", state.mode == "plan") { state.updateMode("plan") }
                ChipButton("✋ اعتماد", state.mode == "ask") { state.updateMode("ask") }
                ChipButton("⚡ تلقائي", state.mode == "auto") { state.updateMode("auto") }
                ChipButton("${state.provider().name} • ${state.modelFor(state.provider())}", false) {
                    state.screen = Screen.Settings
                }
            }
            Spacer(Modifier.height(8.dp))
            Row(verticalAlignment = Alignment.Bottom) {
                OutlinedTextField(
                    value = prompt,
                    onValueChange = { prompt = it },
                    placeholder = { Text("اكتب فكرة التطبيق أو التعديل…", color = C.Muted) },
                    modifier = Modifier.weight(1f),
                    maxLines = 5
                )
                Spacer(Modifier.width(8.dp))
                if (state.running) {
                    Button(
                        onClick = { state.stopRun() },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = C.Red, contentColor = Color.White
                        )
                    ) { Text("إيقاف ⏹", fontWeight = FontWeight.Bold) }
                } else {
                    Button(
                        onClick = {
                            val text = prompt.trim()
                            if (text.isNotEmpty()) {
                                prompt = ""
                                state.startRun(text)
                            }
                        },
                        colors = ButtonDefaults.buttonColors(
                            containerColor = C.Accent, contentColor = C.AccentDark
                        )
                    ) { Text("ابنِ 🚀", fontWeight = FontWeight.Bold) }
                }
            }
        }
    }
}

@Composable
fun MessageBubble(msg: ChatMessage) {
    when (msg.role) {
        "user" -> Box(modifier = Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterStart) {
            Card(
                colors = CardDefaults.cardColors(containerColor = Color(0xFF1E2B12)),
                shape = RoundedCornerShape(16.dp),
                modifier = Modifier.fillMaxWidth(0.92f)
                    .border(1.dp, Color(0xFF3F6212), RoundedCornerShape(16.dp))
            ) {
                Column(modifier = Modifier.padding(12.dp)) {
                    Text("أنت", color = C.Accent, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                    Text(msg.text, color = C.Text, fontSize = 14.sp)
                }
            }
        }
        "plan" -> Card(
            colors = CardDefaults.cardColors(containerColor = Color(0xFF0E2233)),
            shape = RoundedCornerShape(16.dp),
            modifier = Modifier.fillMaxWidth()
                .border(1.dp, Color(0xFF155E75), RoundedCornerShape(16.dp))
        ) {
            Column(modifier = Modifier.padding(12.dp)) {
                Text("📋 خطة التنفيذ", color = C.Cyan, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(4.dp))
                Text(msg.text, color = C.Text, fontSize = 14.sp)
            }
        }
        "tool" -> Text(msg.text, color = C.Muted, fontSize = 12.sp)
        else -> Card(
            colors = CardDefaults.cardColors(containerColor = C.Surface),
            shape = RoundedCornerShape(16.dp),
            modifier = Modifier.fillMaxWidth()
        ) {
            Column(modifier = Modifier.padding(12.dp)) {
                Text("الوكيل 🤖", color = C.Muted, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(2.dp))
                Text(msg.text, color = C.Text, fontSize = 14.sp)
            }
        }
    }
}

// ---------- files tab ----------

@Composable
fun FilesTab(state: AppState) {
    val meta = state.current ?: return
    var query by remember { mutableStateOf("") }
    var searchResults by remember { mutableStateOf<List<Pair<String, String>>>(emptyList()) }
    var showNew by remember { mutableStateOf(false) }
    var deletePath by remember { mutableStateOf<String?>(null) }
    var notice by remember { mutableStateOf("") }

    Column(modifier = Modifier.fillMaxSize().padding(14.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                placeholder = { Text("بحث في الكود…", color = C.Muted) },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            Button(
                onClick = {
                    state.scope.launch {
                        searchResults = withContext(Dispatchers.IO) {
                            state.store.searchText(meta.id, query.trim())
                        }
                        notice = if (query.isBlank()) "" else "وجدت ${searchResults.size} نتيجة"
                    }
                },
                colors = ButtonDefaults.buttonColors(
                    containerColor = C.Accent, contentColor = C.AccentDark
                )
            ) { Text("بحث") }
            OutlinedButton(onClick = { showNew = true }) { Text("＋ ملف", color = C.Text) }
        }
        if (notice.isNotBlank()) {
            Spacer(Modifier.height(6.dp))
            Text(notice, color = C.Muted, fontSize = 12.sp)
        }
        Spacer(Modifier.height(10.dp))

        if (searchResults.isNotEmpty()) {
            LazyColumn(
                modifier = Modifier.heightIn(max = 220.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                items(searchResults) { (path, line) ->
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(C.Surface, RoundedCornerShape(10.dp))
                            .clickable { openEditor(state, path) }
                            .padding(10.dp)
                    ) {
                        Column {
                            CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                                Text(
                                    path, color = C.Cyan, fontFamily = FontFamily.Monospace,
                                    fontSize = 12.sp, maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                Text(
                                    line, color = C.Muted, fontFamily = FontFamily.Monospace,
                                    fontSize = 11.sp, maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                    }
                }
            }
            Spacer(Modifier.height(10.dp))
            HorizontalDivider(color = C.Border)
            Spacer(Modifier.height(10.dp))
        }

        LazyColumn(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(6.dp)
        ) {
            items(state.files, key = { it.path }) { pf ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(C.Surface, RoundedCornerShape(12.dp))
                        .border(1.dp, C.Border, RoundedCornerShape(12.dp))
                        .clickable {
                            if (pf.isText) openEditor(state, pf.path)
                            else notice = "ملف ثنائي (${fmtSize(pf.size)}) — لا يُحرَّر هنا."
                        }
                        .padding(horizontal = 12.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(if (pf.isText) "📄" else "📦", fontSize = 15.sp)
                    Spacer(Modifier.width(8.dp))
                    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                        Text(
                            pf.path, color = C.Text, fontFamily = FontFamily.Monospace,
                            fontSize = 12.sp, maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Text(fmtSize(pf.size), color = C.Muted, fontSize = 11.sp)
                    TextButton(onClick = { deletePath = pf.path }) {
                        Text("🗑", color = C.Red, fontSize = 13.sp)
                    }
                }
            }
        }
    }

    if (showNew) {
        var path by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showNew = false },
            containerColor = C.Surface,
            title = { Text("ملف جديد", color = C.Text) },
            text = {
                OutlinedTextField(
                    value = path, onValueChange = { path = it },
                    label = { Text("المسار مثل lib/page.dart") },
                    singleLine = true, modifier = Modifier.fillMaxWidth()
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        val p = path.trim()
                        if (p.isNotEmpty() && state.store.writeFile(meta.id, p, "")) {
                            state.refreshFiles()
                            showNew = false
                            openEditor(state, p)
                        } else {
                            notice = "مسار غير صالح."
                            showNew = false
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Accent, contentColor = C.AccentDark
                    )
                ) { Text("إنشاء") }
            },
            dismissButton = {
                TextButton(onClick = { showNew = false }) { Text("إلغاء", color = C.Muted) }
            }
        )
    }

    deletePath?.let { path ->
        AlertDialog(
            onDismissRequest = { deletePath = null },
            containerColor = C.Surface,
            title = { Text("حذف الملف؟", color = C.Text) },
            text = { Text(path, color = C.Muted, fontFamily = FontFamily.Monospace) },
            confirmButton = {
                Button(
                    onClick = {
                        state.store.deleteFile(meta.id, path)
                        deletePath = null
                        state.refreshFiles()
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Red, contentColor = Color.White
                    )
                ) { Text("حذف") }
            },
            dismissButton = {
                TextButton(onClick = { deletePath = null }) { Text("إلغاء", color = C.Muted) }
            }
        )
    }
}

fun openEditor(state: AppState, path: String) {
    val meta = state.current ?: return
    val content = state.store.readFile(meta.id, path) ?: return
    state.editingPath = path
    state.editingContent = content
    state.screen = Screen.Editor
}

@Composable
fun EditorScreen(state: AppState) {
    val meta = state.current
    val path = state.editingPath
    if (meta == null || path == null) {
        state.screen = Screen.Workspace
        return
    }
    var saved by remember { mutableStateOf(false) }
    Column(modifier = Modifier.fillMaxSize().imePadding()) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            TextButton(onClick = { state.screen = Screen.Workspace }) {
                Text("→ رجوع", color = C.Accent)
            }
            CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                Text(
                    path, color = C.Cyan, fontFamily = FontFamily.Monospace, fontSize = 13.sp,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f)
                )
            }
            Button(
                onClick = {
                    state.store.writeFile(meta.id, path, state.editingContent)
                    state.refreshFiles()
                    saved = true
                },
                colors = ButtonDefaults.buttonColors(
                    containerColor = C.Accent, contentColor = C.AccentDark
                )
            ) { Text(if (saved) "تم الحفظ ✅" else "حفظ", fontWeight = FontWeight.Bold) }
        }
        HorizontalDivider(color = C.Border)
        CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
            Box(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .background(Color(0xFF0D1117))
                    .verticalScroll(rememberScrollState())
                    .horizontalScroll(rememberScrollState())
                    .padding(14.dp)
            ) {
                BasicTextField(
                    value = state.editingContent,
                    onValueChange = {
                        state.editingContent = it
                        saved = false
                    },
                    textStyle = TextStyle(
                        color = C.Text,
                        fontFamily = FontFamily.Monospace,
                        fontSize = 13.sp,
                        lineHeight = 19.sp
                    ),
                    cursorBrush = SolidColor(C.Accent),
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
    }
}

// ---------- changes tab ----------

@Composable
fun ChangesTab(state: AppState) {
    val meta = state.current ?: return
    var diffs by remember { mutableStateOf<List<Triple<String, String?, String?>>>(emptyList()) }
    var expanded by remember { mutableStateOf<String?>(null) }
    var confirmRestore by remember { mutableStateOf(false) }
    var notice by remember { mutableStateOf("") }
    val checkpointTime = state.store.checkpointTime(meta.id)

    LaunchedEffect(state.files, state.pending) {
        diffs = withContext(Dispatchers.IO) { state.store.diffVsCheckpoint(meta.id) }
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize().padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        if (state.pending.isNotEmpty()) {
            item { PendingCards(state) }
        }
        item {
            SectionCard {
                Text("🛟 نقطة الاستعادة", color = C.Text, fontWeight = FontWeight.Bold)
                Text(
                    if (checkpointTime == null)
                        "لا توجد نقطة استعادة بعد. تُحفظ تلقائيًا قبل أول تعديل في كل تشغيل للوكيل."
                    else "آخر نقطة استعادة: ${fmtDate(checkpointTime)} — قبل آخر تشغيل عدّل ملفات.",
                    color = C.Muted, fontSize = 13.sp
                )
                if (checkpointTime != null) {
                    Spacer(Modifier.height(8.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedButton(
                            onClick = { confirmRestore = true },
                            enabled = !state.running
                        ) {
                            Text("↩ التراجع لنقطة الاستعادة", color = C.Amber)
                        }
                        OutlinedButton(
                            enabled = !state.running,
                            onClick = {
                                state.scope.launch {
                                    withContext(Dispatchers.IO) {
                                        state.store.makeCheckpoint(meta.id)
                                    }
                                    notice = "تم تحديث نقطة الاستعادة للوضع الحالي ✅"
                                    state.refreshFiles()
                                }
                            }
                        ) { Text("حفظ الوضع الحالي كنقطة", color = C.Text) }
                    }
                }
                if (notice.isNotBlank()) {
                    Spacer(Modifier.height(6.dp))
                    Text(notice, color = C.Accent, fontSize = 13.sp)
                }
            }
        }
        item {
            Text(
                "التغييرات منذ نقطة الاستعادة (${diffs.size})",
                color = C.Text, fontWeight = FontWeight.Bold
            )
        }
        if (diffs.isEmpty()) {
            item { Text("لا تغييرات.", color = C.Muted, fontSize = 13.sp) }
        }
        items(diffs, key = { it.first }) { (path, old, new) ->
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(C.Surface, RoundedCornerShape(12.dp))
                    .border(1.dp, C.Border, RoundedCornerShape(12.dp))
                    .padding(10.dp)
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.fillMaxWidth()
                        .clickable { expanded = if (expanded == path) null else path }
                ) {
                    Text(
                        when {
                            old == null -> "✨ جديد"
                            new == null -> "🗑 محذوف"
                            else -> "✏️ معدّل"
                        },
                        color = C.Text, fontSize = 12.sp, fontWeight = FontWeight.Bold
                    )
                    Spacer(Modifier.width(8.dp))
                    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                        Text(
                            path, color = C.Cyan, fontFamily = FontFamily.Monospace,
                            fontSize = 12.sp, maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f)
                        )
                    }
                    Text(if (expanded == path) "▲" else "▼", color = C.Muted)
                }
                if (expanded == path) {
                    Spacer(Modifier.height(8.dp))
                    DiffView(old, new)
                }
            }
        }
        item { Spacer(Modifier.height(20.dp)) }
    }

    if (confirmRestore) {
        AlertDialog(
            onDismissRequest = { confirmRestore = false },
            containerColor = C.Surface,
            title = { Text("التراجع؟", color = C.Text) },
            text = {
                Text(
                    "ستعود كل الملفات إلى ما كانت عليه قبل آخر تشغيل للوكيل، وستفقد التعديلات الحالية.",
                    color = C.Muted
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        confirmRestore = false
                        state.scope.launch {
                            withContext(Dispatchers.IO) {
                                state.store.restoreCheckpoint(meta.id)
                            }
                            state.refreshFiles()
                            notice = "تم التراجع ✅"
                            state.addMessage("tool", "↩ تم التراجع لنقطة الاستعادة.")
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Amber, contentColor = Color.Black
                    )
                ) { Text("تراجع") }
            },
            dismissButton = {
                TextButton(onClick = { confirmRestore = false }) {
                    Text("إلغاء", color = C.Muted)
                }
            }
        )
    }
}

// ---------- github tab ----------

@Composable
fun GitHubTab(state: AppState) {
    val meta = state.current ?: return
    val context = LocalContext.current
    var owner by remember(meta.id) {
        mutableStateOf(meta.githubOwner.ifBlank { state.store.getSetting("gh_owner") })
    }
    var repo by remember(meta.id) { mutableStateOf(meta.githubRepo) }
    var branch by remember(meta.id) { mutableStateOf(meta.branch) }
    var privateRepo by remember { mutableStateOf(true) }
    val token = remember { state.store.getSecret("github_pat") }

    fun saveMetaFields() {
        meta.githubOwner = owner.trim()
        meta.githubRepo = repo.trim()
        meta.branch = branch.trim().ifBlank { "main" }
        state.store.saveMeta(meta)
    }

    fun collectFiles(): Map<String, ByteArray> {
        val out = linkedMapOf<String, ByteArray>()
        for (pf in state.store.listFiles(meta.id)) {
            val f = state.store.safeFile(meta.id, pf.path) ?: continue
            if (f.length() > 20_000_000) continue
            out[pf.path] = f.readBytes()
        }
        return out
    }

    fun pollBuild(gh: GitHub, afterRunId: Long = 0L) {
        state.scope.launch {
            repeat(60) {
                try {
                    val run = gh.latestRun(owner.trim(), repo.trim())
                    if (run != null && run.id > afterRunId) {
                        state.ghRun = run
                        state.ghStatus = "حالة البناء: ${run.status}" +
                            (run.conclusion?.let { " — $it" } ?: "")
                        if (run.status == "completed") {
                            state.ghArtifacts = gh.artifacts(owner.trim(), repo.trim(), run.id)
                            state.ghStatus = if (run.conclusion == "success")
                                "نجح البناء ✅ نزّل الـ APK من الأسفل."
                            else "فشل البناء ❌ افتح سجل GitHub، أو انسخ الخطأ للوكيل ليصلحه."
                            return@launch
                        }
                    }
                } catch (e: Exception) {
                    state.ghStatus = "⚠️ ${(e as? ApiException)?.arabic() ?: e.message}"
                    return@launch
                }
                delay(15_000)
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        if (token.isBlank()) {
            SectionCard {
                Text("اربط GitHub أولًا", color = C.Text, fontWeight = FontWeight.Bold)
                Text(
                    "أضف Fine-grained Token من الإعدادات بصلاحيات Contents وWorkflows وActions. " +
                        "بهذا تدفع المشروع، ويبنيه GitHub Actions، وتنزّل APK جاهزًا من هنا.",
                    color = C.Muted, fontSize = 13.sp
                )
                Spacer(Modifier.height(8.dp))
                Button(
                    onClick = { state.screen = Screen.Settings },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Accent, contentColor = C.AccentDark
                    )
                ) { Text("فتح الإعدادات", fontWeight = FontWeight.Bold) }
            }
        }

        SectionCard {
            Text("المستودع", color = C.Text, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(8.dp))
            OutlinedTextField(
                value = owner, onValueChange = { owner = it },
                label = { Text("اسم المستخدم / المنظمة") }, singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(Modifier.height(8.dp))
            OutlinedTextField(
                value = repo, onValueChange = { repo = it },
                label = { Text("اسم المستودع") }, singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(Modifier.height(8.dp))
            OutlinedTextField(
                value = branch, onValueChange = { branch = it },
                label = { Text("الفرع") }, singleLine = true,
                modifier = Modifier.fillMaxWidth()
            )
            Spacer(Modifier.height(8.dp))
            Row(verticalAlignment = Alignment.CenterVertically) {
                Switch(checked = privateRepo, onCheckedChange = { privateRepo = it })
                Spacer(Modifier.width(8.dp))
                Column {
                    Text("مستودع خاص", color = C.Text, fontSize = 14.sp)
                    Text(
                        "العام = دقائق بناء غير محدودة لكن الكود علني. الخاص = كود مخفي وحصة بناء شهرية.",
                        color = C.Muted, fontSize = 11.sp
                    )
                }
            }
            Spacer(Modifier.height(10.dp))
            Row(
                modifier = Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                OutlinedButton(
                    enabled = !state.ghBusy && token.isNotBlank() && repo.isNotBlank(),
                    onClick = {
                        saveMetaFields()
                        state.ghBusy = true
                        state.ghStatus = "جارٍ إنشاء المستودع…"
                        state.scope.launch {
                            try {
                                val gh = GitHub(token)
                                val created = gh.createRepo(
                                    repo.trim(), privateRepo, meta.name
                                )
                                owner = created.optJSONObject("owner")?.optString("login")
                                    ?: owner
                                saveMetaFields()
                                state.ghStatus = "تم إنشاء المستودع ✅ الآن ادفع المشروع."
                            } catch (e: Exception) {
                                state.ghStatus =
                                    "⚠️ ${(e as? ApiException)?.arabic() ?: e.message}"
                            } finally {
                                state.ghBusy = false
                            }
                        }
                    }
                ) { Text("إنشاء مستودع", color = C.Text) }

                Button(
                    enabled = !state.ghBusy && token.isNotBlank() &&
                        owner.isNotBlank() && repo.isNotBlank(),
                    onClick = {
                        saveMetaFields()
                        state.ghBusy = true
                        state.ghStatus = "جارٍ دفع المشروع…"
                        state.scope.launch {
                            try {
                                val files = withContext(Dispatchers.IO) { collectFiles() }
                                if (files.isEmpty()) {
                                    state.ghStatus = "المشروع فارغ، لا شيء لدفعه."
                                    return@launch
                                }
                                val totalBytes = files.values.sumOf { it.size.toLong() }
                                if (totalBytes > 50_000_000) {
                                    state.ghStatus =
                                        "المشروع كبير جدًا للدفع من الهاتف (${fmtSize(totalBytes)}). صدّر ZIP بدلًا من ذلك."
                                    return@launch
                                }
                                val secrets = GitHub.scanSecrets(files)
                                if (secrets.isNotEmpty()) {
                                    state.ghStatus =
                                        "🛑 توقفت: ملفات قد تحتوي أسرارًا ولن أدفعها: " +
                                        secrets.joinToString("، ") +
                                        " — احذفها أو أزل السر منها ثم أعد الدفع."
                                    return@launch
                                }
                                val sha = GitHub(token).pushProject(
                                    owner.trim(), repo.trim(), branch.trim().ifBlank { "main" },
                                    files, "Wakil: update ${meta.name}"
                                ) { progress -> state.ghStatus = progress }
                                state.ghStatus = "تم الدفع ✅ commit ${sha.take(7)}"
                                state.addMessage(
                                    "tool",
                                    "🐙 دفع المشروع إلى ${owner.trim()}/${repo.trim()} (${sha.take(7)})"
                                )
                            } catch (e: Exception) {
                                state.ghStatus =
                                    "⚠️ ${(e as? ApiException)?.arabic() ?: e.message}"
                            } finally {
                                state.ghBusy = false
                            }
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Accent, contentColor = C.AccentDark
                    )
                ) { Text("دفع المشروع ⤴", fontWeight = FontWeight.Bold) }

                Button(
                    enabled = !state.ghBusy && token.isNotBlank() &&
                        owner.isNotBlank() && repo.isNotBlank(),
                    onClick = {
                        saveMetaFields()
                        state.ghBusy = true
                        state.ghStatus = "جارٍ تشغيل البناء على GitHub Actions…"
                        state.scope.launch {
                            try {
                                val gh = GitHub(token)
                                val baseline = try {
                                    gh.latestRun(owner.trim(), repo.trim())?.id ?: 0L
                                } catch (e: Exception) {
                                    0L
                                }
                                gh.dispatchBuild(
                                    owner.trim(), repo.trim(),
                                    branch.trim().ifBlank { "main" }
                                )
                                state.ghStatus = "بدأ البناء 🏗️ أتابع الحالة تلقائيًا…"
                                delay(6_000)
                                pollBuild(gh, baseline)
                            } catch (e: Exception) {
                                state.ghStatus =
                                    "⚠️ ${(e as? ApiException)?.arabic() ?: e.message}"
                            } finally {
                                state.ghBusy = false
                            }
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = C.Cyan, contentColor = Color.Black
                    )
                ) { Text("بناء APK 🏗️", fontWeight = FontWeight.Bold) }

                OutlinedButton(
                    enabled = !state.ghBusy && token.isNotBlank() &&
                        owner.isNotBlank() && repo.isNotBlank(),
                    onClick = {
                        saveMetaFields()
                        state.ghStatus = "جارٍ تحديث حالة البناء…"
                        pollBuild(GitHub(token))
                    }
                ) { Text("تحديث الحالة", color = C.Text) }
            }
            if (state.ghBusy) {
                Spacer(Modifier.height(8.dp))
                CircularProgressIndicator(color = C.Accent, modifier = Modifier.size(22.dp))
            }
            if (state.ghStatus.isNotBlank()) {
                Spacer(Modifier.height(8.dp))
                Text(state.ghStatus, color = C.Amber, fontSize = 13.sp)
            }
            state.ghRun?.let { run ->
                Spacer(Modifier.height(6.dp))
                TextButton(onClick = {
                    context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(run.url)))
                }) { Text("فتح سجل البناء على GitHub ↗", color = C.Cyan) }
            }
        }

        if (state.ghArtifacts.isNotEmpty()) {
            SectionCard {
                Text("نتيجة البناء", color = C.Text, fontWeight = FontWeight.Bold)
                Spacer(Modifier.height(8.dp))
                state.ghArtifacts.forEach { artifact ->
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(artifact.name, color = C.Text, fontSize = 14.sp)
                            Text(fmtSize(artifact.sizeBytes), color = C.Muted, fontSize = 11.sp)
                        }
                        Button(
                            enabled = !state.ghBusy,
                            onClick = {
                                val run = state.ghRun ?: return@Button
                                state.ghBusy = true
                                state.ghStatus = "جارٍ تنزيل ${artifact.name}…"
                                state.scope.launch {
                                    try {
                                        val zipFile = File(
                                            context.cacheDir, "${artifact.name}.zip"
                                        )
                                        GitHub(token).downloadArtifact(
                                            owner.trim(), repo.trim(), artifact.id, zipFile
                                        )
                                        val apk = withContext(Dispatchers.IO) {
                                            extractApk(zipFile, context.cacheDir)
                                        }
                                        if (apk != null) {
                                            state.downloadedApk = apk
                                            state.ghStatus =
                                                "تم تنزيل APK ✅ (${fmtSize(apk.length())})"
                                        } else {
                                            state.ghStatus =
                                                "نزّلت الـ Artifact لكن لا APK بداخله."
                                        }
                                    } catch (e: Exception) {
                                        state.ghStatus =
                                            "⚠️ ${(e as? ApiException)?.arabic() ?: e.message}"
                                    } finally {
                                        state.ghBusy = false
                                    }
                                }
                            },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = C.Accent, contentColor = C.AccentDark
                            )
                        ) { Text("تنزيل", fontWeight = FontWeight.Bold) }
                    }
                }
                state.downloadedApk?.let { apk ->
                    Spacer(Modifier.height(10.dp))
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Button(
                            onClick = {
                                val uri = FileProvider.getUriForFile(
                                    context, context.packageName + ".fileprovider", apk
                                )
                                val intent = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(
                                        uri, "application/vnd.android.package-archive"
                                    )
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                context.startActivity(intent)
                            },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = C.Accent, contentColor = C.AccentDark
                            )
                        ) { Text("تثبيت APK 📲", fontWeight = FontWeight.Bold) }
                        OutlinedButton(onClick = {
                            val uri = FileProvider.getUriForFile(
                                context, context.packageName + ".fileprovider", apk
                            )
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "application/vnd.android.package-archive"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            context.startActivity(Intent.createChooser(intent, "مشاركة APK"))
                        }) { Text("مشاركة", color = C.Text) }
                    }
                }
            }
        }

        SectionCard {
            Text("كيف يعمل البناء؟", color = C.Text, fontWeight = FontWeight.Bold)
            Text(
                "1) أنشئ المستودع (أو استخدم موجودًا). 2) ادفع المشروع. 3) اضغط «بناء APK» فيعمل " +
                    ".github/workflows/build.yml على GitHub Actions بالتوقيع الموحد من BuildBox " +
                    "(سر SIGNING_KEY_BASE64 في إعدادات المستودع)، ويرفع APK كـ Artifact. " +
                    "4) نزّله وثبّته من هنا. إن فشل البناء، افتح السجل وانسخ الخطأ للوكيل في تبويب الوكيل ليصلحه، ثم ادفع وابنِ من جديد.",
                color = C.Muted, fontSize = 12.sp
            )
        }
        Spacer(Modifier.height(20.dp))
    }
}

fun extractApk(zipFile: File, destDir: File): File? {
    ZipInputStream(zipFile.inputStream().buffered()).use { zip ->
        var entry = zip.nextEntry
        while (entry != null) {
            if (!entry.isDirectory && entry.name.lowercase().endsWith(".apk")) {
                val safeName = entry.name.substringAfterLast('/')
                    .replace(Regex("[^A-Za-z0-9._\\-]"), "_")
                val out = File(destDir, safeName)
                out.outputStream().use { zip.copyTo(it) }
                return out
            }
            entry = zip.nextEntry
        }
    }
    return null
}
