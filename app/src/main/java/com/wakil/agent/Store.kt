package com.wakil.agent

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.InputStream
import java.security.KeyStore
import java.util.UUID
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

data class ProjectMeta(
    val id: String,
    var name: String,
    var template: String,
    var created: Long,
    var updated: Long,
    var githubOwner: String = "",
    var githubRepo: String = "",
    var branch: String = "main"
) {
    fun toJson(): JSONObject = JSONObject()
        .put("id", id).put("name", name).put("template", template)
        .put("created", created).put("updated", updated)
        .put("githubOwner", githubOwner).put("githubRepo", githubRepo)
        .put("branch", branch)

    companion object {
        fun fromJson(o: JSONObject): ProjectMeta = ProjectMeta(
            id = o.optString("id"),
            name = o.optString("name", "مشروع"),
            template = o.optString("template", "empty"),
            created = o.optLong("created"),
            updated = o.optLong("updated"),
            githubOwner = o.optString("githubOwner"),
            githubRepo = o.optString("githubRepo"),
            branch = o.optString("branch", "main").ifBlank { "main" }
        )
    }
}

data class ChatMessage(val role: String, var text: String, val ts: Long = System.currentTimeMillis())

data class ProjectFile(val path: String, val size: Long, val isText: Boolean)

class Store(private val context: Context) {
    private val root: File = File(context.filesDir, "projects").apply { mkdirs() }
    private val prefs = context.getSharedPreferences("settings", Context.MODE_PRIVATE)
    private val secretPrefs = context.getSharedPreferences("secrets", Context.MODE_PRIVATE)

    // ---------- settings ----------
    fun getSetting(key: String, def: String = ""): String = prefs.getString(key, def) ?: def
    fun putSetting(key: String, value: String) = prefs.edit().putString(key, value).apply()

    // ---------- secrets (Android Keystore AES-GCM) ----------
    private fun secretKey(): SecretKey {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getEntry("wakil_master", null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        gen.init(
            KeyGenParameterSpec.Builder(
                "wakil_master",
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return gen.generateKey()
    }

    fun putSecret(name: String, value: String): Boolean {
        if (value.isEmpty()) {
            secretPrefs.edit().remove(name).apply()
            return true
        }
        repeat(2) { attempt ->
            try {
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(Cipher.ENCRYPT_MODE, secretKey())
                val iv = Base64.encodeToString(cipher.iv, Base64.NO_WRAP)
                val ct = Base64.encodeToString(
                    cipher.doFinal(value.toByteArray(Charsets.UTF_8)), Base64.NO_WRAP
                )
                secretPrefs.edit().putString(name, "$iv:$ct").apply()
                return true
            } catch (e: Exception) {
                // Key may have been invalidated (lock-screen change): drop and regenerate once.
                if (attempt == 0) {
                    try {
                        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
                            .deleteEntry("wakil_master")
                    } catch (ignored: Exception) {
                    }
                }
            }
        }
        return false
    }

    fun getSecret(name: String): String {
        val raw = secretPrefs.getString(name, null) ?: return ""
        return try {
            val parts = raw.split(":", limit = 2)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(
                Cipher.DECRYPT_MODE, secretKey(),
                GCMParameterSpec(128, Base64.decode(parts[0], Base64.NO_WRAP))
            )
            String(cipher.doFinal(Base64.decode(parts[1], Base64.NO_WRAP)), Charsets.UTF_8)
        } catch (e: Exception) {
            ""
        }
    }

    // ---------- projects ----------
    private fun projectDir(id: String) = File(root, id)
    fun filesDir(id: String): File = File(projectDir(id), "files").apply { mkdirs() }
    private fun metaFile(id: String) = File(projectDir(id), "meta.json")

    fun listProjects(): List<ProjectMeta> {
        val dirs = root.listFiles()?.filter { it.isDirectory } ?: return emptyList()
        return dirs.mapNotNull { d ->
            val mf = File(d, "meta.json")
            if (!mf.exists()) null
            else try { ProjectMeta.fromJson(JSONObject(mf.readText())) } catch (e: Exception) { null }
        }.sortedByDescending { it.updated }
    }

    fun createProject(name: String, template: String): ProjectMeta {
        val now = System.currentTimeMillis()
        val meta = ProjectMeta(UUID.randomUUID().toString().take(12), name, template, now, now)
        filesDir(meta.id)
        saveMeta(meta)
        for ((path, content) in Templates.filesFor(template, name)) {
            writeFile(meta.id, path, content)
        }
        saveChat(meta.id, emptyList(), emptyList())
        return meta
    }

    fun saveMeta(meta: ProjectMeta) {
        meta.updated = System.currentTimeMillis()
        projectDir(meta.id).mkdirs()
        metaFile(meta.id).writeText(meta.toJson().toString())
    }

    fun deleteProject(id: String) {
        projectDir(id).deleteRecursively()
    }

    // ---------- files ----------
    /** Resolve a model/user supplied relative path safely inside the project. Null if unsafe. */
    fun safeFile(projectId: String, relPath: String): File? {
        val clean = relPath.trim().replace('\\', '/').removePrefix("./").trim('/')
        if (clean.isEmpty() || clean.contains("..") || clean.startsWith("/") ||
            clean.contains(':') || clean == ".git" || clean.startsWith(".git/")
        ) return null
        val base = filesDir(projectId).canonicalFile
        val target = File(base, clean).canonicalFile
        if (!target.path.startsWith(base.path + File.separator) && target.path != base.path) return null
        return target
    }

    fun listFiles(projectId: String): List<ProjectFile> {
        val base = filesDir(projectId)
        if (!base.exists()) return emptyList()
        return base.walkTopDown()
            .filter { it.isFile }
            .map { f ->
                val rel = f.relativeTo(base).path.replace('\\', '/')
                ProjectFile(rel, f.length(), isTextPath(rel))
            }
            .sortedBy { it.path.lowercase() }
            .toList()
    }

    fun readFile(projectId: String, path: String): String? {
        val f = safeFile(projectId, path) ?: return null
        if (!f.exists() || !f.isFile) return null
        if (f.length() > 1_000_000) return null
        return try { f.readText(Charsets.UTF_8) } catch (e: Exception) { null }
    }

    fun writeFile(projectId: String, path: String, content: String): Boolean {
        val f = safeFile(projectId, path) ?: return false
        if (content.length > 2_000_000 || f.isDirectory) return false
        return try {
            f.parentFile?.mkdirs()
            f.writeText(content, Charsets.UTF_8)
            true
        } catch (e: Exception) {
            false
        }
    }

    fun deleteFile(projectId: String, path: String): Boolean {
        val f = safeFile(projectId, path) ?: return false
        return f.exists() && f.delete()
    }

    fun searchText(projectId: String, query: String): List<Pair<String, String>> {
        if (query.isBlank()) return emptyList()
        val out = mutableListOf<Pair<String, String>>()
        for (pf in listFiles(projectId)) {
            if (!pf.isText || pf.size > 500_000) continue
            val text = readFile(projectId, pf.path) ?: continue
            text.lineSequence().forEachIndexed { i, line ->
                if (line.contains(query, ignoreCase = true) && out.size < 100) {
                    out.add(pf.path to "${i + 1}: ${line.trim().take(140)}")
                }
            }
        }
        return out
    }

    // ---------- chat + tasks ----------
    fun saveChat(projectId: String, messages: List<ChatMessage>, tasks: List<Pair<String, Boolean>>) {
        val arr = JSONArray()
        messages.takeLast(200).forEach { m ->
            arr.put(JSONObject().put("role", m.role).put("text", m.text).put("ts", m.ts))
        }
        val tArr = JSONArray()
        tasks.forEach { (t, done) -> tArr.put(JSONObject().put("text", t).put("done", done)) }
        val obj = JSONObject().put("messages", arr).put("tasks", tArr)
        File(projectDir(projectId), "chat.json").writeText(obj.toString())
    }

    fun loadChat(projectId: String): Pair<List<ChatMessage>, List<Pair<String, Boolean>>> {
        val f = File(projectDir(projectId), "chat.json")
        if (!f.exists()) return emptyList<ChatMessage>() to emptyList()
        return try {
            val obj = JSONObject(f.readText())
            val msgs = mutableListOf<ChatMessage>()
            val arr = obj.optJSONArray("messages") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val o = arr.getJSONObject(i)
                msgs.add(ChatMessage(o.optString("role"), o.optString("text"), o.optLong("ts")))
            }
            val tasks = mutableListOf<Pair<String, Boolean>>()
            val tArr = obj.optJSONArray("tasks") ?: JSONArray()
            for (i in 0 until tArr.length()) {
                val o = tArr.getJSONObject(i)
                tasks.add(o.optString("text") to o.optBoolean("done"))
            }
            msgs to tasks
        } catch (e: Exception) {
            emptyList<ChatMessage>() to emptyList()
        }
    }

    // ---------- checkpoint ----------
    fun makeCheckpoint(projectId: String) {
        val cp = File(projectDir(projectId), "checkpoint")
        cp.deleteRecursively()
        val dest = File(cp, "files").apply { mkdirs() }
        filesDir(projectId).copyRecursively(dest, overwrite = true)
        File(cp, "time.txt").writeText(System.currentTimeMillis().toString())
    }

    fun checkpointTime(projectId: String): Long? {
        val f = File(projectDir(projectId), "checkpoint/time.txt")
        return if (f.exists()) f.readText().trim().toLongOrNull() else null
    }

    fun restoreCheckpoint(projectId: String): Boolean {
        val src = File(projectDir(projectId), "checkpoint/files")
        if (!src.exists()) return false
        val dest = filesDir(projectId)
        dest.deleteRecursively()
        dest.mkdirs()
        src.copyRecursively(dest, overwrite = true)
        return true
    }

    /** path -> (oldContent or null, newContent or null) for files differing from checkpoint. */
    fun diffVsCheckpoint(projectId: String): List<Triple<String, String?, String?>> {
        val cpDir = File(projectDir(projectId), "checkpoint/files")
        if (!cpDir.exists()) return emptyList()
        val cur = listFiles(projectId).associate { it.path to readFile(projectId, it.path) }
        val old = mutableMapOf<String, String?>()
        cpDir.walkTopDown().filter { it.isFile }.forEach { f ->
            val rel = f.relativeTo(cpDir).path.replace('\\', '/')
            old[rel] = try { f.readText(Charsets.UTF_8) } catch (e: Exception) { null }
        }
        val out = mutableListOf<Triple<String, String?, String?>>()
        for (path in (cur.keys + old.keys).sorted()) {
            if (cur[path] != old[path]) out.add(Triple(path, old[path], cur[path]))
        }
        return out
    }

    // ---------- zip ----------
    fun exportZip(projectId: String, projectName: String): File {
        val safeName = projectName.replace(Regex("[^A-Za-z0-9_\\- ]"), "").trim().ifBlank { "project" }
        val out = File(context.cacheDir, "$safeName.zip")
        val base = filesDir(projectId)
        ZipOutputStream(out.outputStream().buffered()).use { zip ->
            base.walkTopDown().filter { it.isFile }.forEach { f ->
                val rel = f.relativeTo(base).path.replace('\\', '/')
                zip.putNextEntry(ZipEntry(rel))
                f.inputStream().use { it.copyTo(zip) }
                zip.closeEntry()
            }
        }
        return out
    }

    /** Import a ZIP as a new project. Returns meta or null on failure. Zip-slip safe. */
    fun importZip(input: InputStream, name: String): ProjectMeta? {
        val meta = createProject(name, "empty")
        // remove template README so the import is exact
        deleteFile(meta.id, "README.md")
        var count = 0
        var total = 0L
        // detect a single top folder wrapping everything
        val entries = mutableListOf<Pair<String, ByteArray>>()
        try {
            ZipInputStream(input.buffered()).use { zip ->
                var entry = zip.nextEntry
                while (entry != null) {
                    if (!entry.isDirectory) {
                        count++
                        if (count > 2000) {
                            deleteProject(meta.id)
                            return null
                        }
                        val out = java.io.ByteArrayOutputStream()
                        val buffer = ByteArray(64 * 1024)
                        var entrySize = 0L
                        while (true) {
                            val read = zip.read(buffer)
                            if (read < 0) break
                            entrySize += read
                            total += read
                            if (entrySize > 20_000_000 || total > 60_000_000) {
                                deleteProject(meta.id)
                                return null
                            }
                            out.write(buffer, 0, read)
                        }
                        entries.add(entry.name.replace('\\', '/') to out.toByteArray())
                    }
                    entry = zip.nextEntry
                }
            }
        } catch (e: Exception) {
            deleteProject(meta.id)
            return null
        }
        if (entries.isEmpty()) {
            deleteProject(meta.id)
            return null
        }
        val firstSegs = entries.map { it.first.substringBefore('/') }.toSet()
        val stripPrefix = if (firstSegs.size == 1 && entries.all { it.first.contains('/') }) {
            firstSegs.first() + "/"
        } else ""
        var written = 0
        for ((rawPath, bytes) in entries) {
            val path = rawPath.removePrefix(stripPrefix)
            if (path.isBlank() || path.startsWith("__MACOSX")) continue
            val target = safeFile(meta.id, path) ?: continue
            target.parentFile?.mkdirs()
            target.writeBytes(bytes)
            written++
        }
        if (written == 0) {
            deleteProject(meta.id)
            return null
        }
        saveMeta(meta)
        return meta
    }

    companion object {
        private val textExt = setOf(
            "kt", "kts", "java", "dart", "py", "js", "ts", "tsx", "jsx", "html", "css",
            "json", "xml", "yml", "yaml", "md", "txt", "gradle", "properties", "toml",
            "sh", "gitignore", "env", "sql", "php", "rb", "go", "rs", "c", "cpp", "h",
            "swift", "vue", "svelte", "lock", "cfg", "ini", "csv"
        )

        fun isTextPath(path: String): Boolean {
            val name = path.substringAfterLast('/').lowercase()
            if (name in setOf("dockerfile", "makefile", "license", "readme", ".gitignore")) return true
            val ext = name.substringAfterLast('.', "")
            return ext in textExt
        }
    }
}

/** Simple LCS line diff. Returns lines prefixed with "+ ", "- " or "  ". */
fun lineDiff(oldText: String?, newText: String?, maxLines: Int = 500): List<String> {
    val oldLines = (oldText ?: "").lines()
    val newLines = (newText ?: "").lines()
    if (oldLines.size > maxLines || newLines.size > maxLines) {
        val out = mutableListOf<String>()
        oldLines.take(60).forEach { out.add("- $it") }
        if (oldLines.size > 60) out.add("- … (${oldLines.size - 60} سطر آخر)")
        newLines.take(60).forEach { out.add("+ $it") }
        if (newLines.size > 60) out.add("+ … (${newLines.size - 60} سطر آخر)")
        return out
    }
    val n = oldLines.size
    val m = newLines.size
    val dp = Array(n + 1) { IntArray(m + 1) }
    for (i in n - 1 downTo 0) {
        for (j in m - 1 downTo 0) {
            dp[i][j] = if (oldLines[i] == newLines[j]) dp[i + 1][j + 1] + 1
            else maxOf(dp[i + 1][j], dp[i][j + 1])
        }
    }
    val out = mutableListOf<String>()
    var i = 0
    var j = 0
    while (i < n && j < m) {
        when {
            oldLines[i] == newLines[j] -> { out.add("  ${oldLines[i]}"); i++; j++ }
            dp[i + 1][j] >= dp[i][j + 1] -> { out.add("- ${oldLines[i]}"); i++ }
            else -> { out.add("+ ${newLines[j]}"); j++ }
        }
    }
    while (i < n) { out.add("- ${oldLines[i]}"); i++ }
    while (j < m) { out.add("+ ${newLines[j]}"); j++ }
    // collapse long unchanged runs
    val collapsed = mutableListOf<String>()
    var run = 0
    for (line in out) {
        if (line.startsWith("  ")) {
            run++
            if (run <= 3) collapsed.add(line)
            else if (run == 4) collapsed.add("  …")
        } else {
            run = 0
            collapsed.add(line)
        }
    }
    return collapsed
}
