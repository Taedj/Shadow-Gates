package com.shadowgates.shadow_gates

import android.media.SoundPool
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** A single pending set shares the game's SoundPool. Only the main looper
 * handles sample IDs, timeout, teardown and publication of a completed set. */
internal class BundleSounds(private val pool: SoundPool, private val cacheDir: File) {
    private class Batch(
        val activate: Boolean,
        val reply: MethodChannel.Result
    ) {
        val ids = mutableMapOf<String, Int>()
        val waiting = mutableSetOf<Int>()
    }

    private val main = Handler(Looper.getMainLooper())
    private var pending: Batch? = null
    private var active: Map<String, Int> = emptyMap()
    private val timeout = Runnable { pending?.let { finish(it, "timeout") } }

    operator fun get(clip: String): Int? = active[clip]

    fun load(clips: Map<String, ByteArray>, activate: Boolean, reply: MethodChannel.Result) {
        if (pending != null) {
            reply.error("busy", "Sound bundle is loading", null)
            return
        }
        val batch = Batch(activate, reply)
        pending = batch
        if (clips.isEmpty()) {
            finish(batch)
            return
        }
        main.postDelayed(timeout, 10000L)
        // File writes can be several MB. Never block the game or overwrite
        // a previous load's file while the decoder still holds its descriptor.
        Thread {
            val files = mutableMapOf<String, File>()
            val written = runCatching {
                for ((clip, bytes) in clips) {
                    val file = File.createTempFile("sg-cue-", ".wav", cacheDir)
                    files[clip] = file
                    file.writeBytes(bytes)
                }
            }
            main.post {
                try {
                    if (pending !== batch) return@post
                    written.getOrThrow()
                    for ((clip, file) in files) {
                        val id = pool.load(file.absolutePath, 1)
                        check(id != 0)
                        batch.ids[clip] = id
                        batch.waiting.add(id)
                    }
                } catch (_: Exception) {
                    finish(batch, "audio")
                } finally {
                    // SoundPool.load(path) opens its own descriptor before returning.
                    files.values.forEach { it.delete() }
                }
            }
        }.start()
    }

    fun onLoaded(id: Int, status: Int) {
        val batch = pending ?: return
        if (!batch.waiting.remove(id)) return
        if (status != 0) finish(batch, "decode")
        else if (batch.waiting.isEmpty()) finish(batch)
    }

    private fun finish(batch: Batch, error: String? = null) {
        if (pending !== batch) return
        pending = null
        main.removeCallbacks(timeout)
        val retire = if (error == null && batch.activate) {
            val previous = active
            active = batch.ids
            previous
        } else {
            batch.ids
        }
        retire.values.forEach { pool.unload(it) }
        if (error == null) batch.reply.success(null)
        else batch.reply.error(error, "Sound bundle failed: $error", null)
    }

    fun close() {
        pending?.let { finish(it, "closed") }
        active = emptyMap()
        // The activity releases the shared pool immediately after close.
    }
}
