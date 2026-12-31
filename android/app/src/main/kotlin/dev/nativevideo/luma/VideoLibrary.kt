package dev.nativevideo.luma

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.database.Cursor
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.media.ThumbnailUtils
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.util.Size
import androidx.core.content.edit
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicLong

/** A read-only library scan and a separate, user-confirmed deletion request. */
class VideoLibrary(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "dev.nativevideo.luma/library")
    private val resolver = activity.contentResolver
    private class StorageLimit : java.io.IOException()
    private val incoming = IncomingVideos(resolver)
    private val requests = Executors.newSingleThreadExecutor()

    fun receive(intent: Intent?, notify: Boolean = true) {
        if (!closed && incoming.receive(intent)) {
            operation.incrementAndGet()
            if (notify) channel.invokeMethod("view", null)
        }
    }

    private val preferences = activity.getSharedPreferences("luma.access", Context.MODE_PRIVATE)
    private val main = Handler(Looper.getMainLooper())
    private val scans = Executors.newSingleThreadExecutor()
    private val deletion = VideoDeletion(activity, scans)
    // A malformed private movie can stall MediaMetadataRetriever even after
    // the caller times out. Keep the MediaStore cursor independent.
    private val metadata = Executors.newSingleThreadExecutor()
    private val images = Executors.newFixedThreadPool(2)
    private val sources = Executors.newSingleThreadExecutor()
    private val operation = AtomicLong()
    private val collection = MediaStore.Video.Media.EXTERNAL_CONTENT_URI
    private var cursor: Cursor? = null
    private var revision = 0
    private var pending: MethodChannel.Result? = null
    private var observing = false
    @Volatile private var closed = false
    private val changed = Runnable { if (!closed) channel.invokeMethod("changed", null) }
    private val observer = object : ContentObserver(main) {
        override fun onChange(selfChange: Boolean) {
            main.removeCallbacks(changed)
            main.postDelayed(changed, 550)
        }
    }

    init {
        sources.execute { reclaimSessionInputs() }
        channel.setMethodCallHandler(::handle)
    }

    private fun granted(name: String) =
        activity.checkSelfPermission(name) == PackageManager.PERMISSION_GRANTED

    private fun permissions(): Array<String> = when {
        Build.VERSION.SDK_INT >= 34 -> arrayOf(
            Manifest.permission.READ_MEDIA_VIDEO, Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED)
        Build.VERSION.SDK_INT >= 33 -> arrayOf(Manifest.permission.READ_MEDIA_VIDEO)
        else -> arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
    }

    private fun access(): String {
        val primary = permissions()[0]
        return when {
            granted(primary) -> "full"
            Build.VERSION.SDK_INT >= 34 && granted(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED) -> "limited"
            !preferences.getBoolean(primary, false) -> "initial"
            activity.shouldShowRequestPermissionRationale(primary) -> "denied"
            else -> "blocked"
        }
    }

    fun onPermission(requestCode: Int) {
        deletion.onPermission(requestCode)
        if (requestCode != REQUEST) return
        val result = pending ?: return
        pending = null
        result.success(access())
    }

    fun onDeleteResult(requestCode: Int, resultCode: Int) =
        deletion.onResult(requestCode, resultCode)

    private fun request(result: MethodChannel.Result) {
        if (pending != null) { result.success(access()); return }
        val requested = permissions()
        pending = result
        preferences.edit { putBoolean(requested[0], true) }
        activity.requestPermissions(requested, REQUEST)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "view" -> {
                val load = incoming.take()
                if (load == null) result.success(null) else execute(requests, result, load)
            }
            "access" -> result.success(access())
            "request" -> request(result)
            "deleteVideos" -> deletion.start(call, result)
            "settings" -> {
                val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", activity.packageName, null))
                try {
                    activity.startActivity(intent)
                    result.success(true)
                } catch (_: Exception) { result.success(false) }
            }
            "release" -> execute(sources, result) {
                val file = File(call.argument<String>("path")!!)
                if (file.name.startsWith(sessionPrefix) && file.parentFile == sessionFolder() &&
                    file.isFile && file.canonicalFile == file) file.delete()
                null
            }
            "cancel" -> { operation.incrementAndGet(); result.success(null) }
            "begin" -> {
                if (!observing) {
                    try {
                        resolver.registerContentObserver(collection, true, observer)
                        observing = true
                    } catch (_: SecurityException) { /* Refresh on resume still works. */ }
                }
                execute(scans, result) { begin() }
            }
            "page" -> execute(scans, result) { page(call) }
            "thumbnail" -> execute(images, result) {
                // Some older providers allocate a full-resolution bitmap before
                // scaling. A missing poster should leave the row playable.
                try { thumbnail(call) } catch (_: OutOfMemoryError) { null }
            }
            "describe" -> execute(metadata, result) { describe(document(call)) }
            "resolve" -> {
                val probe = call.argument<Boolean>("probe") == true
                val ticket = if (probe) operation.get() else operation.incrementAndGet()
                execute(sources, result) { resolve(call, ticket, probe) }
            }
            else -> result.notImplemented()
        }
    }

    private fun execute(executor: java.util.concurrent.ExecutorService,
                        result: MethodChannel.Result, action: () -> Any?) {
        executor.execute {
            try {
                val output = action()
                main.post { if (!closed) result.success(output) }
            } catch (_: StorageLimit) {
                main.post { if (!closed) result.error("storage", "Insufficient storage", null) }
            } catch (_: SecurityException) {
                main.post { if (!closed) result.error("access", "Access changed", null) }
            } catch (_: Exception) {
                main.post { if (!closed) result.error("unavailable", "Local video unavailable", null) }
            }
        }
    }

    private fun begin(): Map<String, Int> {
        cursor?.close()
        cursor = null
        val names = arrayOf(
            MediaStore.Video.Media._ID, MediaStore.Video.Media.DISPLAY_NAME,
            MediaStore.Video.Media.DATE_ADDED, MediaStore.Video.Media.DURATION,
            MediaStore.Video.Media.WIDTH, MediaStore.Video.Media.HEIGHT,
            MediaStore.Video.Media.DATE_MODIFIED, MediaStore.Video.Media.SIZE
        )
        val where = if (Build.VERSION.SDK_INT >= 29) "is_pending = 0" else null
        cursor = resolver.query(collection, names, where, null, "date_added DESC, _id DESC")
            ?: error("Media unavailable")
        val count = cursor!!.count
        if (count == 0) { cursor?.close(); cursor = null }
        return mapOf("count" to count, "revision" to ++revision)
    }

    private fun page(call: MethodCall): List<Map<String, Any>> {
        require(call.argument<Int>("revision") == revision)
        val data = cursor ?: return emptyList()
        val start = (call.argument<Int>("start") ?: 0).coerceAtLeast(0)
        val end = minOf(start + (call.argument<Int>("limit") ?: 120).coerceIn(1, 256), data.count)
        val items = ArrayList<Map<String, Any>>()
        try {
            for (i in start until end) {
                if (!data.moveToPosition(i)) break
                items.add(mapOf(
                    "id" to "ms:${data.getLong(0)}:${data.getLong(2)}",
                    "name" to (data.getString(1) ?: "Video ${data.getLong(0)}"),
                    "added" to data.getLong(2) * 1000, "duration" to data.getLong(3),
                    "width" to data.getInt(4), "height" to data.getInt(5),
                    "modified" to data.getLong(6) * 1000, "bytes" to data.getLong(7)
                ))
            }
        } finally {
            if (end >= data.count) { data.close(); cursor = null }
        }
        return items
    }

    private fun media(call: MethodCall): Uri {
        val id = call.argument<String>("id")!!.split(':')
        require(id.size == 3 && id.first() == "ms")
        return ContentUris.withAppendedId(collection, id[1].toLong())
    }

    // The only non-MediaStore files the bridge may inspect are user imports.
    private fun document(call: MethodCall): File {
        val file = File(call.argument<String>("path")!!).canonicalFile
        val folder = File(activity.applicationInfo.dataDir, "app_flutter/Movies").canonicalFile
        require(file.parentFile == folder && file.isFile)
        return file
    }

    private fun describe(file: File): Map<String, Long> {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(file.path)
            fun value(key: Int) = retriever.extractMetadata(key)?.toLongOrNull() ?: 0L
            return mapOf(
                "duration" to value(MediaMetadataRetriever.METADATA_KEY_DURATION),
                "width" to value(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH),
                "height" to value(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            )
        } finally { retriever.release() }
    }

    @Suppress("DEPRECATION")
    private fun thumbnail(call: MethodCall): ByteArray? {
        val edge = (call.argument<Int>("edge") ?: 420).coerceIn(128, 960)
        val size = Size(edge, (edge * 9 / 16).coerceAtLeast(96))
        val bitmap = if (call.hasArgument("path")) {
            val file = document(call)
            if (Build.VERSION.SDK_INT >= 29) ThumbnailUtils.createVideoThumbnail(file, size, null)
            else ThumbnailUtils.createVideoThumbnail(file.path, MediaStore.Video.Thumbnails.MINI_KIND)
        } else {
            val uri = media(call)
            if (Build.VERSION.SDK_INT >= 29) resolver.loadThumbnail(uri, size, null)
            else MediaStore.Video.Thumbnails.getThumbnail(resolver, ContentUris.parseId(uri),
                MediaStore.Video.Thumbnails.MINI_KIND, null)
        } ?: return null
        try {
            return ByteArrayOutputStream().use {
                if (bitmap.compress(Bitmap.CompressFormat.JPEG, 86, it)) it.toByteArray() else null
            }
        } finally { bitmap.recycle() }
    }

    @Suppress("DEPRECATION")
    private fun resolve(call: MethodCall, ticket: Long, probe: Boolean): String? {
        if (closed || operation.get() != ticket) return null
        val id = call.argument<String>("id") ?: return null
        if (id.startsWith("view:")) {
            if (probe) return null
            val uri = incoming.uri(id) ?: return null
            val name = call.argument<String>("name")
            // Only use direct paths from the system MediaStore, never from
            // arbitrary providers or extras of the incoming intent.
            if (uri.authority == MediaStore.AUTHORITY &&
                uri.path?.matches(Regex("/(external|external_primary)/video/media/[0-9]+")) == true &&
                access() == "full") {
                val direct = try {
                    resolver.query(uri, arrayOf(MediaStore.Video.Media.DATA), null, null, null)
                        ?.use { if (it.moveToFirst()) it.getString(0) else null }
                } catch (_: Exception) { null }
                if (direct != null && File(direct).let { it.isFile && it.canRead() }) return direct
            }
            return copyToCache(uri, name, ticket, call.argument<Number>("bytes")?.toLong() ?: 0)
        }
        val uri = media(call)
        val added = id.substringAfterLast(':').toLong()
        val path = resolver.query(uri,
            arrayOf(MediaStore.Video.Media.DATA, MediaStore.Video.Media.DATE_ADDED),
            null, null, null)?.use { row ->
            if (!row.moveToFirst() || row.getLong(1) != added) return null
            row.getString(0)
        }
        // Direct paths avoid duplicating large movies. Some scoped-storage
        // providers allow only a descriptor, especially on Android 10.
        if (path != null && File(path).let { it.isFile && it.canRead() }) return path
        if (probe) return null
        return copyToCache(uri, path, ticket)
    }

    private fun sessionFolder(): File {
        val folder = File(activity.cacheDir.canonicalFile, "luma-session")
        check(folder.canonicalFile == folder)
        return folder
    }

    // A scoped URI grant may require staging an entire movie. If the OS kills
    // playback, Back cannot release that input. Sweep only earlier processes'
    // private files on the serial source worker, before any new reads.
    private fun reclaimSessionInputs() {
        try {
            sessionFolder().listFiles()?.forEach { file ->
                if (!file.name.startsWith(sessionPrefix) && sessionInput.matches(file.name) &&
                    file.isFile && file.canonicalFile == file) file.delete()
            }
        } catch (_: Exception) {
            // Cache storage may be unavailable. Direct playback is independent.
        }
    }

    private fun copyToCache(uri: Uri, path: String?, ticket: Long, expected: Long = 0): String? {
        val directory = sessionFolder().apply { mkdirs() }
        val reserve = 192L * 1024 * 1024
        val limit = minOf(16L * 1024 * 1024 * 1024, directory.usableSpace - reserve)
        if (limit <= 0 || expected > limit) throw StorageLimit()
        var bytes = 0L
        val output = File.createTempFile(sessionPrefix, ".${path?.substringAfterLast('.')?.takeIf {
            it.matches(Regex("[A-Za-z0-9]{1,8}")) } ?: "mp4"}", directory)
        try {
            resolver.openInputStream(uri)!!.use { input ->
                output.outputStream().buffered().use { stream ->
                    val buffer = ByteArray(128 * 1024)
                    while (true) {
                        if (closed || operation.get() != ticket) error("Cancelled")
                        val count = input.read(buffer)
                        if (count < 0) break
                        if (bytes + count > limit ||
                            ((bytes shr 23) != ((bytes + count) shr 23) && directory.usableSpace < reserve)) {
                            throw StorageLimit()
                        }
                        stream.write(buffer, 0, count)
                        bytes += count
                    }
                }
            }
            if (closed || operation.get() != ticket || bytes <= 0) error("Cancelled")
            if (expected > 0 && bytes != expected) error("Partial file")
            return output.path
        } catch (failure: Exception) {
            output.delete()
            throw failure
        }
    }

    fun close() {
        closed = true
        deletion.close()
        operation.incrementAndGet()
        channel.setMethodCallHandler(null)
        main.removeCallbacks(changed)
        if (observing) resolver.unregisterContentObserver(observer)
        scans.execute { cursor?.close(); cursor = null }
        scans.shutdown()
        metadata.shutdownNow()
        sources.shutdown()
        requests.shutdownNow()
        images.shutdown()
    }

    private companion object {
        const val REQUEST = 6327
        // Luma runs in one process. Activity recreation shares this token.
        val sessionPrefix = "video-${UUID.randomUUID().toString().replace("-", "")}-"
        val sessionInput = Regex("""video-[0-9a-f]{32}-[0-9]{1,19}\.[A-Za-z0-9]{1,8}""")
    }
}
