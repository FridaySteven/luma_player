package dev.nativevideo.luma

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import java.util.UUID

/** Keep the last URI grant in memory. Never trust a path or filename supplied
 * by another application. Resolution only accepts the ID of the active grant. */
internal class IncomingVideos(private val resolver: ContentResolver) {
    private data class Entry(val uri: Uri, val id: String)

    @Volatile private var current: Entry? = null
    private var pending = false

    fun receive(intent: Intent?): Boolean {
        if (intent?.action != Intent.ACTION_VIEW) return false
        val uri = intent.data ?: return false
        if (uri.scheme != ContentResolver.SCHEME_CONTENT || uri.authority.isNullOrEmpty() ||
            intent.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION == 0) return false
        val type = intent.type?.lowercase() ?: return false
        if (!type.startsWith("video/") && type !in setOf(
                "application/x-matroska", "application/mp4", "application/mxf",
                "application/vnd.rn-realmedia", "application/vnd.rn-realmedia-vbr"
            )) return false
        val id = UUID.nameUUIDFromBytes(uri.toString().toByteArray(Charsets.UTF_8))
        current = Entry(uri, "view:$id")
        pending = true
        return true
    }

    fun take(): (() -> Map<String, Any>?)? {
        val entry = current ?: return null
        if (!pending) return null
        pending = false
        return {
            val columns = arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
            var name = "Video"
            var bytes = 0L
            try {
                resolver.query(entry.uri, columns, null, null, null)?.use { row ->
                    if (row.moveToFirst()) {
                        val title = row.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        val length = row.getColumnIndex(OpenableColumns.SIZE)
                        if (title >= 0) name = row.getString(title)?.substringAfterLast('/')
                            ?.filterNot { it.isISOControl() }?.take(240)?.trim()
                            ?.takeIf { it.isNotEmpty() } ?: name
                        if (length >= 0) bytes = row.getLong(length).coerceAtLeast(0)
                    }
                }
            } catch (_: Exception) {
                // A provider may allow reads without supplying a metadata cursor.
            }
            if (current !== entry) null else mapOf(
                "id" to entry.id, "name" to name, "bytes" to bytes,
            )
        }
    }

    fun uri(id: String): Uri? = current?.takeIf { it.id == id }?.uri
}
