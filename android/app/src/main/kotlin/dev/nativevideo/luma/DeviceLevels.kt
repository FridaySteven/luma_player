package dev.nativevideo.luma

import android.app.Activity
import android.media.AudioManager
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

/** Only the player window overrides brightness. Volume follows the media output. */
internal class DeviceLevels(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "dev.nativevideo.luma/levels")
    private val audio = activity.getSystemService(AudioManager::class.java)
    private var originalBrightness: Float? = null
    private var appliedBrightness: Float? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            if (call.method == "restore") {
                restore()
                result.success(null)
                return
            }
            val target = when (call.method) {
                "read" -> null
                "write" -> call.argument<Number>("value")?.toDouble()
                    ?.takeIf { it.isFinite() }?.coerceIn(0.0, 1.0)
                    ?: return result.error("argument", "Invalid level", null)
                else -> return result.notImplemented()
            }
            if (activity.isFinishing || activity.isDestroyed ||
                (target != null && !activity.hasWindowFocus())) {
                result.success(null)
                return
            }
            result.success(when (call.argument<String>("level")) {
                "brightness" -> brightness(target)
                "volume" -> volume(target)
                else -> null
            })
        } catch (_: RuntimeException) {
            // Some routes have fixed volume or deny changes under device policy.
            result.success(null)
        }
    }

    private fun brightness(value: Double?): Double? {
        val window = activity.window
        val attributes = window.attributes
        if (value != null) {
            if (originalBrightness == null) originalBrightness = attributes.screenBrightness
            attributes.screenBrightness = value.coerceAtLeast(0.01).toFloat()
            window.attributes = attributes
            appliedBrightness = attributes.screenBrightness
        }
        if (attributes.screenBrightness >= 0) return attributes.screenBrightness.toDouble()
        val setting = Settings.System.getInt(
            activity.contentResolver, Settings.System.SCREEN_BRIGHTNESS, -1,
        )
        return if (setting < 0) null else (setting / 255.0).coerceIn(0.0, 1.0)
    }

    private fun volume(value: Double?): Double? {
        val manager = audio ?: return null
        if (manager.isVolumeFixed) return null
        val stream = AudioManager.STREAM_MUSIC
        val min = if (Build.VERSION.SDK_INT >= 28) manager.getStreamMinVolume(stream) else 0
        val span = manager.getStreamMaxVolume(stream) - min
        if (span <= 0) return null
        if (value != null) {
            val step = min + (value * span).roundToInt()
            if (step != manager.getStreamVolume(stream)) manager.setStreamVolume(stream, step, 0)
        }
        return ((manager.getStreamVolume(stream) - min).toDouble() / span).coerceIn(0.0, 1.0)
    }

    fun restore() {
        val original = originalBrightness ?: return
        val window = activity.window
        val attributes = window.attributes
        if (attributes.screenBrightness == appliedBrightness) {
            attributes.screenBrightness = original
            window.attributes = attributes
        }
        originalBrightness = null
        appliedBrightness = null
    }

    fun close() {
        restore()
        channel.setMethodCallHandler(null)
    }
}
