package com.agentcode.app.core

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Base64
import java.io.File

/** An attachment picked by the user, already copied into private storage, ready to send. */
data class PendingFile(
    /** "image" or "file". */
    val kind: String,
    val name: String,
    val localPath: String,
    val mimeType: String,
    val sizeBytes: Long
)

/** Import / decode helpers for images and text files. */
object Media {

    private val TEXTUAL_EXTENSIONS = setOf(
        "kt", "kts", "java", "gradle", "py", "js", "mjs", "ts", "tsx", "jsx",
        "c", "h", "cpp", "hpp", "cc", "cxx", "cs", "go", "rs", "swift", "php",
        "rb", "sql", "sh", "bash", "zsh", "json", "yaml", "yml", "xml", "html",
        "htm", "css", "scss", "md", "markdown", "txt", "toml", "properties",
        "env", "csv", "ini", "conf", "log", "bat", "ps1", "dart", "m", "mm",
        "scala", "pl", "lua", "vue", "svelte", "proto", "tf", "dockerfile",
        "makefile", "gitignore", "r", "jl"
    )

    fun attachmentsDir(context: Context): File {
        val dir = File(context.filesDir, "attachments")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    /** Copies a picked image into private storage, downscaled to at most [maxDim] px. */
    fun importImage(context: Context, uri: Uri, maxDim: Int = 1280): PendingFile? {
        val displayName = queryDisplayName(context, uri) ?: "photo"
        val bitmap = decodeScaled(context, uri, maxDim) ?: return null
        val target = File(attachmentsDir(context), "${Utils.newId()}.jpg")
        return try {
            java.io.FileOutputStream(target).use { out ->
                bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out)
            }
            PendingFile(
                kind = "image",
                name = displayName,
                localPath = target.absolutePath,
                mimeType = "image/jpeg",
                sizeBytes = target.length()
            )
        } finally {
            bitmap.recycle()
        }
    }

    /** Copies a picked (text/code) file into private storage, capped at 256 KB. Returns null
     *  if the file extension is not a known textual type. */
    fun importFile(context: Context, uri: Uri): PendingFile? {
        val name = queryDisplayName(context, uri) ?: return null
        val ext = name.substringAfterLast('.', "").lowercase()
        if (ext.isNotEmpty() && ext !in TEXTUAL_EXTENSIONS) return null
        val safeExt = if (ext.isEmpty()) "txt" else ext
        val target = File(attachmentsDir(context), "${Utils.newId()}.$safeExt")
        val maxBytes = 256L * 1024L
        var total = 0L
        var capped = false
        val stream = try {
            context.contentResolver.openInputStream(uri)
        } catch (e: Exception) {
            null
        } ?: return null
        stream.use { input ->
            java.io.FileOutputStream(target).use { out ->
                val buf = ByteArray(8192)
                while (true) {
                    val read = try {
                        input.read(buf)
                    } catch (e: Exception) {
                        break
                    }
                    if (read < 0) break
                    if (total + read > maxBytes) {
                        val allowed = (maxBytes - total).toInt()
                        if (allowed > 0) out.write(buf, 0, allowed)
                        capped = true
                        break
                    }
                    out.write(buf, 0, read)
                    total += read
                }
            }
        }
        if (total == 0L && !capped) return null
        val displayName = if (capped) "$name (first 256 KB)" else name
        val mime = try {
            context.contentResolver.getType(uri)
        } catch (e: Exception) {
            null
        } ?: "text/plain"
        return PendingFile(
            kind = "file",
            name = displayName,
            localPath = target.absolutePath,
            mimeType = mime,
            sizeBytes = target.length()
        )
    }

    /** Decodes a stored image file for display, scaled to at most [maxDim] px. */
    fun decodeBitmapScaled(path: String, maxDim: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= maxDim && bounds.outHeight / (sample * 2) >= maxDim) {
            sample *= 2
        }
        return BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    /** Reads a stored text file for prompt building, capped in characters. */
    fun readTextCapped(file: File, maxChars: Int): String {
        val text = try {
            String(file.readBytes(), Charsets.UTF_8)
        } catch (e: Exception) {
            return ""
        }
        return if (text.length <= maxChars) text else text.take(maxChars) + "\n…(file truncated)"
    }

    /** Encodes a stored image file as a data URI for vision content parts. */
    fun imageBase64DataUri(file: File, mimeType: String): String? {
        val bytes = try {
            file.readBytes()
        } catch (e: Exception) {
            return null
        }
        if (bytes.isEmpty() || bytes.size > 4 * 1024 * 1024) return null
        return "data:$mimeType;base64," + Base64.encodeToString(bytes, Base64.NO_WRAP)
    }

    private fun decodeScaled(context: Context, uri: Uri, maxDim: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        val opened = try {
            context.contentResolver.openInputStream(uri)
        } catch (e: Exception) {
            null
        } ?: return null
        opened.use { BitmapFactory.decodeStream(it, null, bounds) }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= maxDim && bounds.outHeight / (sample * 2) >= maxDim) {
            sample *= 2
        }
        val stream = try {
            context.contentResolver.openInputStream(uri)
        } catch (e: Exception) {
            null
        } ?: return null
        return stream.use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = sample }) }
    }

    private fun queryDisplayName(context: Context, uri: Uri): String? {
        return try {
            val cursor = context.contentResolver.query(uri, null, null, null, null)
            cursor?.use {
                val idx = it.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && it.moveToFirst()) it.getString(idx) else null
            } ?: uri.lastPathSegment
        } catch (e: Exception) {
            uri.lastPathSegment
        }
    }
}
