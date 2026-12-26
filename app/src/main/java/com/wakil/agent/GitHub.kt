package com.wakil.agent

import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.util.concurrent.TimeUnit

data class GhRun(val id: Long, val status: String, val conclusion: String?, val url: String, val createdAt: String)
data class GhArtifact(val id: Long, val name: String, val sizeBytes: Long)

class GitHub(private val token: String) {
    private val client = OkHttpClient.Builder()
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(120, TimeUnit.SECONDS)
        .build()
    private val noRedirect = client.newBuilder().followRedirects(false).build()

    private fun request(method: String, path: String, body: JSONObject? = null): Pair<Int, String> {
        val builder = Request.Builder()
            .url("https://api.github.com$path")
            .header("Authorization", "Bearer $token")
            .header("Accept", "application/vnd.github+json")
            .header("X-GitHub-Api-Version", "2022-11-28")
        when (method) {
            "GET" -> builder.get()
            "POST" -> builder.post((body?.toString() ?: "{}").toRequestBody("application/json".toMediaType()))
            "PATCH" -> builder.patch((body?.toString() ?: "{}").toRequestBody("application/json".toMediaType()))
            "PUT" -> builder.put((body?.toString() ?: "{}").toRequestBody("application/json".toMediaType()))
        }
        val resp = try {
            client.newCall(builder.build()).execute()
        } catch (e: IOException) {
            throw ApiException(0, "لا يوجد اتصال بالإنترنت أو انقطع الاتصال بـ GitHub.")
        }
        resp.use {
            return it.code to (it.body?.string() ?: "")
        }
    }

    private fun ensure(code: Int, body: String, what: String) {
        if (code !in 200..299) {
            val msg = try { JSONObject(body).optString("message") } catch (e: Exception) { body.take(300) }
            val hint = when (code) {
                401 -> "توكن GitHub غير صالح أو منتهي."
                403 -> "التوكن لا يملك الصلاحية المطلوبة. تأكد من صلاحيات Contents وWorkflows وActions (قراءة وكتابة)."
                404 -> "غير موجود: تحقق من اسم المستخدم/المستودع وأن التوكن يصل إليه."
                422 -> "GitHub رفض الطلب (قد يكون الاسم مستخدمًا أو الفرع غير موجود)."
                else -> ""
            }
            throw ApiException(code, "$what فشل ($code): $msg $hint")
        }
    }

    suspend fun validateUser(): String = withContext(Dispatchers.IO) {
        val (code, body) = request("GET", "/user")
        ensure(code, body, "التحقق من التوكن")
        JSONObject(body).optString("login")
    }

    suspend fun createRepo(name: String, privateRepo: Boolean, description: String): JSONObject =
        withContext(Dispatchers.IO) {
            val payload = JSONObject()
                .put("name", name)
                .put("private", privateRepo)
                .put("description", description)
                .put("auto_init", true)
            val (code, body) = request("POST", "/user/repos", payload)
            ensure(code, body, "إنشاء المستودع")
            JSONObject(body)
        }

    /**
     * Push the whole project as one commit via the Git Data API
     * (blobs -> tree -> commit -> ref). Full replace: files removed locally
     * disappear from the repo too.
     */
    suspend fun pushProject(
        owner: String,
        repo: String,
        branch: String,
        files: Map<String, ByteArray>,
        message: String,
        onProgress: (String) -> Unit
    ): String = withContext(Dispatchers.IO) {
        // current head (may not exist)
        val (refCode, refBody) = request("GET", "/repos/$owner/$repo/git/ref/heads/$branch")
        var parentSha: String? = null
        if (refCode == 200) {
            parentSha = JSONObject(refBody).getJSONObject("object").optString("sha")
        } else if (refCode != 404) {
            ensure(refCode, refBody, "قراءة الفرع")
        }

        val treeEntries = JSONArray()
        var i = 0
        for ((path, bytes) in files) {
            i++
            if (i % 10 == 0 || i == files.size) onProgress("رفع الملفات $i/${files.size}…")
            val blobBody = JSONObject()
                .put("content", Base64.encodeToString(bytes, Base64.NO_WRAP))
                .put("encoding", "base64")
            val (bc, bb) = request("POST", "/repos/$owner/$repo/git/blobs", blobBody)
            ensure(bc, bb, "رفع $path")
            val sha = JSONObject(bb).optString("sha")
            treeEntries.put(
                JSONObject().put("path", path).put("mode", "100644")
                    .put("type", "blob").put("sha", sha)
            )
        }

        onProgress("إنشاء الـ commit…")
        val (tc, tb) = request(
            "POST", "/repos/$owner/$repo/git/trees",
            JSONObject().put("tree", treeEntries)
        )
        ensure(tc, tb, "إنشاء الشجرة")
        val treeSha = JSONObject(tb).optString("sha")

        val commitBody = JSONObject().put("message", message).put("tree", treeSha)
        if (parentSha != null) commitBody.put("parents", JSONArray().put(parentSha))
        val (cc, cb) = request("POST", "/repos/$owner/$repo/git/commits", commitBody)
        ensure(cc, cb, "إنشاء الـ commit")
        val commitSha = JSONObject(cb).optString("sha")

        if (parentSha != null) {
            val (uc, ub) = request(
                "PATCH", "/repos/$owner/$repo/git/refs/heads/$branch",
                JSONObject().put("sha", commitSha).put("force", false)
            )
            ensure(uc, ub, "تحديث الفرع")
        } else {
            val (uc, ub) = request(
                "POST", "/repos/$owner/$repo/git/refs",
                JSONObject().put("ref", "refs/heads/$branch").put("sha", commitSha)
            )
            ensure(uc, ub, "إنشاء الفرع")
        }
        commitSha
    }

    suspend fun dispatchBuild(owner: String, repo: String, branch: String, workflow: String = "build.yml") {
        withContext(Dispatchers.IO) {
            val (code, body) = request(
                "POST", "/repos/$owner/$repo/actions/workflows/$workflow/dispatches",
                JSONObject().put("ref", branch)
            )
            if (code == 404) {
                throw ApiException(
                    404,
                    "لم أجد workflow باسم $workflow على فرع $branch. ادفع المشروع أولًا وتأكد أن .github/workflows/build.yml موجود."
                )
            }
            ensure(code, body, "تشغيل البناء")
        }
    }

    suspend fun latestRun(owner: String, repo: String): GhRun? = withContext(Dispatchers.IO) {
        val (code, body) = request(
            "GET", "/repos/$owner/$repo/actions/runs?per_page=5&event=workflow_dispatch"
        )
        ensure(code, body, "قراءة حالة البناء")
        val runs = JSONObject(body).optJSONArray("workflow_runs") ?: JSONArray()
        if (runs.length() == 0) return@withContext null
        val r = runs.getJSONObject(0)
        GhRun(
            id = r.optLong("id"),
            status = r.optString("status"),
            conclusion = if (r.isNull("conclusion")) null else r.optString("conclusion"),
            url = r.optString("html_url"),
            createdAt = r.optString("created_at")
        )
    }

    suspend fun artifacts(owner: String, repo: String, runId: Long): List<GhArtifact> =
        withContext(Dispatchers.IO) {
            val (code, body) = request("GET", "/repos/$owner/$repo/actions/runs/$runId/artifacts")
            ensure(code, body, "قراءة الـ Artifacts")
            val arr = JSONObject(body).optJSONArray("artifacts") ?: JSONArray()
            (0 until arr.length()).map {
                val o = arr.getJSONObject(it)
                GhArtifact(o.optLong("id"), o.optString("name"), o.optLong("size_in_bytes"))
            }
        }

    /** Download artifact ZIP (302 to signed URL; auth header must not follow). */
    suspend fun downloadArtifact(owner: String, repo: String, artifactId: Long, dest: File): File =
        withContext(Dispatchers.IO) {
            val req = Request.Builder()
                .url("https://api.github.com/repos/$owner/$repo/actions/artifacts/$artifactId/zip")
                .header("Authorization", "Bearer $token")
                .header("Accept", "application/vnd.github+json")
                .get().build()
            val resp = try {
                noRedirect.newCall(req).execute()
            } catch (e: IOException) {
                throw ApiException(0, "انقطع الاتصال أثناء التنزيل.")
            }
            val location = resp.use {
                if (it.code in 300..399) it.header("Location")
                else throw ApiException(it.code, "تنزيل الـ Artifact فشل (${it.code}).")
            } ?: throw ApiException(0, "GitHub لم يرسل رابط التنزيل.")
            val dl = Request.Builder().url(location).get().build()
            val dlResp = try {
                client.newCall(dl).execute()
            } catch (e: IOException) {
                throw ApiException(0, "انقطع الاتصال أثناء التنزيل.")
            }
            dlResp.use {
                if (!it.isSuccessful) throw ApiException(it.code, "تنزيل الملف فشل (${it.code}).")
                val body = it.body ?: throw ApiException(0, "ملف فارغ.")
                dest.parentFile?.mkdirs()
                body.byteStream().use { input ->
                    dest.outputStream().buffered().use { output -> input.copyTo(output) }
                }
            }
            dest
        }

    companion object {
        private val secretPatterns = listOf(
            Regex("""sk-[A-Za-z0-9]{20,}"""),
            Regex("""ghp_[A-Za-z0-9]{20,}"""),
            Regex("""github_pat_[A-Za-z0-9_]{20,}"""),
            Regex("""AIza[A-Za-z0-9_\-]{20,}"""),
            Regex("""-----BEGIN (RSA |EC )?PRIVATE KEY-----""")
        )

        /** Returns list of suspicious paths that should not be pushed. */
        fun scanSecrets(files: Map<String, ByteArray>): List<String> {
            val bad = mutableListOf<String>()
            for ((path, bytes) in files) {
                val name = path.substringAfterLast('/').lowercase()
                if (name.endsWith(".keystore") || name.endsWith(".jks") || name == ".env" ||
                    name.startsWith(".env.")
                ) {
                    bad.add(path)
                    continue
                }
                if (bytes.size > 500_000) continue
                val text = try { String(bytes, Charsets.UTF_8) } catch (e: Exception) { continue }
                if (secretPatterns.any { it.containsMatchIn(text) }) bad.add(path)
            }
            return bad
        }
    }
}
