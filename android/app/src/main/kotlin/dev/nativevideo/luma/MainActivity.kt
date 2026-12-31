package dev.nativevideo.luma

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var library: VideoLibrary? = null
    private var levels: DeviceLevels? = null

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        library?.receive(intent)
    }

    override fun onPause() {
        levels?.restore()
        super.onPause()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (library?.onDeleteResult(requestCode, resultCode) == true) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        library?.onPermission(requestCode)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        levels?.close()
        levels = null
        library?.close()
        library = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        levels = DeviceLevels(this, flutterEngine.dartExecutor.binaryMessenger)
        library = VideoLibrary(this, flutterEngine.dartExecutor.binaryMessenger)
        // The first library scan consumes this grant before requesting gallery
        // access. A second notification could race it on engine startup.
        library?.receive(intent, notify = false)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app.lifecycle",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "moveTaskToBack" -> {
                    moveTaskToBack(true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
