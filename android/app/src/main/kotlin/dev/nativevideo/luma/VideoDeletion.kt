package dev.nativevideo.luma

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.IntentSender
import android.content.pm.PackageManager
import android.database.Cursor
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ExecutorService

/** Only accepts versioned video IDs from the library. No path or incoming URI
 * is ever passed to a delete operation. The app has already shown its warning. */
internal class VideoDeletion(
    private val activity: Activity,
    private val worker: ExecutorService,
) {
    private val resolver = activity.contentResolver
    private val collection = MediaStore.Video.Media.EXTERNAL_CONTENT_URI
    private data class Item(
        val id: String, val uri: Uri, val added: Long, val name: String,
        val modified: Long, val bytes: Long,
    )

    private class Request(val items: List<Item>, val result: MethodChannel.Result) {
        val removed = mutableListOf<String>()
    }

    @Volatile private var pending: Request? = null

    fun start(call: MethodCall, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "Deletion already in progress", null)
            return
        }
        val items = try {
            val rows = requireNotNull(call.argument<List<Map<String, Any>>>("items"))
            require(rows.size in 1..2000)
            val ids = mutableSetOf<Long>()
            rows.map { row ->
                val id = row["id"] as String
                val parts = id.split(':')
                require(parts.size == 3 && parts[0] == "ms")
                val number = parts[1].toLong()
                val added = parts[2].toLong()
                require(number > 0 && added >= 0 && ids.add(number))
                Item(id, ContentUris.withAppendedId(collection, number), added, row["name"] as String,
                    (row["modified"] as Number).toLong(), (row["bytes"] as Number).toLong())
            }
        } catch (_: Exception) {
            result.error("invalid", "Invalid video selection", null)
            return
        }
        val request = Request(items, result)
        pending = request
        try {
            if (Build.VERSION.SDK_INT <= 29 && !canWrite()) {
                activity.requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), WRITE)
            } else {
                submit(request)
            }
        } catch (_: Exception) {
            finish(request)
        }
    }

    private fun canWrite() = activity.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
        PackageManager.PERMISSION_GRANTED

    fun onPermission(code: Int) {
        if (code != WRITE || Build.VERSION.SDK_INT >= 30) return
        val request = pending ?: return
        if (canWrite()) submit(request) else finish(request, cancelled = true)
    }

    fun onResult(code: Int, result: Int): Boolean {
        if (code != CONSENT) return false
        val request = pending ?: return true
        when {
            result != Activity.RESULT_OK -> finish(request, cancelled = true)
            // createDeleteRequest performs the operation itself. Never issue
            // a second delete after the system returns the result.
            Build.VERSION.SDK_INT >= 30 -> submit(request, verify = true)
            else -> finish(request)
        }
        return true
    }

    private fun submit(request: Request, verify: Boolean = false) {
        worker.execute {
            try {
                when {
                    verify -> checkRows(request, afterDelete = true)
                    Build.VERSION.SDK_INT >= 30 -> {
                        checkRows(request, afterDelete = false)
                        if (pending !== request) return@execute
                        val consent = MediaStore.createDeleteRequest(resolver, request.items.map { it.uri })
                        prompt(request, consent.intentSender)
                        return@execute
                    }
                    else -> deleteLegacy(request)
                }
            } catch (_: Exception) {
                // Keep any confirmed partial result for history reconciliation.
            }
            activity.runOnUiThread { finish(request) }
        }
    }

    private val columns = arrayOf(MediaStore.Video.Media._ID, MediaStore.Video.Media.DATE_ADDED,
        MediaStore.Video.Media.DISPLAY_NAME, MediaStore.Video.Media.DATE_MODIFIED, MediaStore.Video.Media.SIZE)

    private fun Cursor.matches(item: Item) = getLong(0) == ContentUris.parseId(item.uri) &&
        getLong(1) == item.added && (getString(2) ?: "Video ${getLong(0)}") == item.name &&
        getLong(3) * 1000 == item.modified && getLong(4) == item.bytes

    // Some Android 10 providers revoke a one-item write grant before
    // unlinking the video and still report one deleted row. Use Android's
    // legacy batch path only through API 29. Read the provider path solely
    // to check the outcome. All deletions still address individual video URIs.
    @Suppress("DEPRECATION")
    private fun deleteLegacy(request: Request) {
        require(Build.VERSION.SDK_INT <= 29 && canWrite())
        if (Build.VERSION.SDK_INT == 29) require(Environment.isExternalStorageLegacy())
        val projection = columns + MediaStore.Video.Media.DATA
        for (item in request.items) {
            if (pending !== request) return
            val path = resolver.query(item.uri, projection, null, null, null)?.use { row ->
                if (row.moveToFirst() && row.matches(item)) row.getString(columns.size) else null
            } ?: continue
            val file = File(path)
            if (!file.isFile || file.length() != item.bytes || pending !== request) continue
            if (resolver.delete(item.uri, null, null) != 1) continue
            if (!file.exists()) {
                request.removed.add(item.id)
            } else {
                MediaScannerConnection.scanFile(activity, arrayOf(path), null, null)
            }
        }
    }

    // Check large selections in bounded queries instead of two provider
    // round trips per video. An inaccessible cursor never proves deletion.
    private fun checkRows(request: Request, afterDelete: Boolean) {
        for (page in request.items.chunked(400)) {
            if (pending !== request) return
            val missing = page.associateBy { ContentUris.parseId(it.uri) }.toMutableMap()
            val where = "${MediaStore.Video.Media._ID} IN (${page.joinToString(",") { "?" }})"
            val args = missing.keys.map { it.toString() }.toTypedArray()
            requireNotNull(resolver.query(collection, columns, where, args, null)).use { row ->
                while (row.moveToNext()) {
                    val item = requireNotNull(missing.remove(row.getLong(0)))
                    if (!afterDelete) require(row.matches(item))
                }
            }
            if (afterDelete) request.removed.addAll(missing.values.map { it.id })
            else require(missing.isEmpty())
        }
    }

    private fun prompt(request: Request, sender: IntentSender) {
        activity.runOnUiThread {
            if (pending !== request) return@runOnUiThread
            try {
                activity.startIntentSenderForResult(sender, CONSENT, null, 0, 0, 0)
            } catch (_: Exception) {
                finish(request)
            }
        }
    }

    private fun finish(request: Request, cancelled: Boolean = false) {
        if (pending !== request) return
        pending = null
        request.result.success(mapOf("removed" to request.removed, "cancelled" to cancelled))
    }

    fun close() {
        pending = null
    }

    private companion object {
        const val CONSENT = 6328
        const val WRITE = 6329
    }
}
