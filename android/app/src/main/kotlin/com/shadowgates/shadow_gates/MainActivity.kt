package com.shadowgates.shadow_gates

import android.content.Intent
import android.content.pm.ApplicationInfo
import android.media.AudioAttributes
import android.media.SoundPool
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private val mapRequest = 7643
    private var pending: MethodChannel.Result? = null
    private var apkUpdater: GitHubApkUpdater? = null
    private var soundPool: SoundPool? = null
    private var bundleSounds: BundleSounds? = null
    private val soundIds = mutableMapOf<String, Int>()
    private val loadingClips = mutableMapOf<Int, Pair<String, MethodChannel.Result>>()
    private val soundTimeouts = Handler(Looper.getMainLooper())
    private val allowedClips = setOf("arise", "crit", "dash", "domain", "level_up", "slash")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        setupSfxChannel(flutterEngine)
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) return
        apkUpdater = GitHubApkUpdater(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shadow_gates/maps")
            .setMethodCallHandler { call, result ->
                if (call.method == "bundleStorage") {
                    @Suppress("DEPRECATION")
                    val info = packageManager.getPackageInfo(packageName, 0)
                    @Suppress("DEPRECATION")
                    val code = if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                    result.success(mapOf(
                        "packageId" to packageName,
                        "directory" to java.io.File(noBackupFilesDir, "dev-bundles").absolutePath,
                        "versionCode" to code,
                    ))
                } else if (call.method != "pick") {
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

    private fun setupSfxChannel(flutterEngine: FlutterEngine) {
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val pool = SoundPool.Builder().setMaxStreams(6).setAudioAttributes(attrs).build()
        soundPool = pool
        val bundles = if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) {
            BundleSounds(pool, cacheDir)
        } else null
        bundleSounds = bundles
        pool.setOnLoadCompleteListener { loadedPool, id, status ->
            if (loadedPool !== soundPool) return@setOnLoadCompleteListener
            bundles?.onLoaded(id, status)
            val (clip, reply) = loadingClips.remove(id) ?: return@setOnLoadCompleteListener
            if (status == 0) {
                soundIds.put(clip, id)?.let { previous -> loadedPool.unload(previous) }
                reply.success(null)
            } else {
                loadedPool.unload(id)
                reply.error("decode", "Cannot decode $clip", null)
            }
        }
        for (clip in allowedClips) {
            runCatching {
                assets.openFd("flutter_assets/assets/sfx/$clip.wav").use { afd ->
                    soundIds[clip] = pool.load(afd, 1)
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shadow_gates/sfx")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "play" -> {
                        val clip = call.argument<String>("clip")
                        val id = clip?.let { bundles?.get(it) ?: soundIds[it] }
                        if (id != null) {
                            pool.play(id, 0.85f, 0.85f, 1, 0, 1.0f)
                        }
                        result.success(null)
                    }
                    "loadBundle" -> {
                        val clips = call.argument<Map<String, ByteArray>>("clips")
                        val activate = call.argument<Boolean>("activate")
                        if (bundles == null) {
                            result.notImplemented()
                        } else if (activate == null || clips == null || clips.any { (clip, bytes) ->
                            clip !in allowedClips || bytes.size !in 44..2_000_000
                        }) {
                            result.error("invalid_clip", "Invalid sound bundle", null)
                        } else {
                            bundles.load(clips, activate, result)
                        }
                    }
                    "loadOverride" -> {
                        val clip = call.argument<String>("clip")
                        val bytes = call.argument<ByteArray>("bytes")
                        if (clip == null || clip !in allowedClips || bytes == null || bytes.size !in 1..2_000_000) {
                            result.error("invalid_clip", "Invalid audio slot or size", null)
                        } else if (loadingClips.values.any { it.first == clip }) {
                            result.error("busy", "Audio clip is loading", null)
                        } else {
                            try {
                                val file = java.io.File(cacheDir, "sfx_$clip.wav")
                                file.writeBytes(bytes)
                                val id = pool.load(file.absolutePath, 1)
                                check(id != 0) { "SoundPool rejected $clip" }
                                loadingClips[id] = clip to result
                                soundTimeouts.postDelayed({
                                    val request = loadingClips.remove(id)
                                    if (request != null) {
                                        pool.unload(id)
                                        request.second.error("timeout", "Audio load timed out", null)
                                    }
                                }, 10000L)
                            } catch (error: Exception) {
                                result.error("audio", error.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        soundTimeouts.removeCallbacksAndMessages(null)
        loadingClips.values.forEach { it.second.error("closed", "Audio stopped", null) }
        loadingClips.clear()
        bundleSounds?.close()
        bundleSounds = null
        soundPool?.release()
        soundPool = null
        soundIds.clear()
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
