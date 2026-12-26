package com.shadowgates.shadow_gates

import android.content.Intent
import android.content.pm.ApplicationInfo
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val mapRequest = 7643
    private var pending: MethodChannel.Result? = null
    private var apkUpdater: GitHubApkUpdater? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) return
        apkUpdater = GitHubApkUpdater(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shadow_gates/maps")
            .setMethodCallHandler { call, result ->
                if (call.method != "pick") {
                    result.notImplemented()
                } else if (pending != null) {
                    result.error("busy", "A picker is already open", null)
                } else {
                    pending = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    }
                    try {
                        startActivityForResult(intent, mapRequest)
                    } catch (error: Exception) {
                        pending = null
                        result.error("picker", error.message, null)
                    }
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        apkUpdater?.close()
        apkUpdater = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == GitHubApkUpdater.PERMISSION_REQUEST && apkUpdater != null) {
            apkUpdater?.onPermissionReturn()
            return
        }
        if (requestCode != mapRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val callback = pending ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            pending = null
            callback.success(null)
            return
        }
        Thread {
            val bytes = runCatching {
                require(uri.scheme == "content")
                val output = ByteArrayOutputStream()
                requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                    val buffer = ByteArray(4096)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        require(output.size() + count <= 65536)
                        output.write(buffer, 0, count)
                    }
                }
                output.toByteArray()
            }
            runOnUiThread {
                pending = null
                bytes.fold(
                    onSuccess = { callback.success(it) },
                    onFailure = { callback.error("read", it.message, null) },
                )
            }
        }.start()
    }
}
