package com.shadowgates.shadow_gates

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InterruptedIOException
import java.net.URI
import java.security.MessageDigest
import java.util.concurrent.Executors
import javax.net.ssl.HttpsURLConnection

private const val MAX_INDEX_BYTES = 32 * 1024
private const val MAX_APK_BYTES = 384L * 1024 * 1024

internal class GitHubApkUpdater(
    private val activity: MainActivity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "shadow_gates/apk_updates")
    private val worker = Executors.newSingleThreadExecutor()
    private val directory = File(activity.cacheDir, "verified-update")
    private val apk = File(directory, "update.apk")
    private val partial = File(activity.cacheDir, "sg-update.partial.apk")
    private val preferences = activity.getSharedPreferences("apk_updates", 0)
    @Volatile private var canceled = false
    @Volatile private var closed = false
    private var downloading = false
    private var verified = false

    init {
        worker.execute {
            partial.delete()
            apk.delete()
        }
        channel.setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getUrl" -> result.success(preferences.getString("index_url", null))
            "setUrl" -> {
                preferences.edit().putString("index_url", call.argument<String>("url")).apply()
                result.success(null)
            }
            "check" -> worker.execute {
                runCatching {
                    val url = requireNotNull(call.argument<String>("url"))
                    val source = readIndex(url)
                    mapOf(
                        "index" to source,
                        "packageId" to activity.packageName,
                        "versionCode" to versionCode(installed()),
                        "sdk" to Build.VERSION.SDK_INT,
                    )
                }.deliver(result)
            }
            "download" -> {
                if (downloading) {
                    result.error("busy", null, null)
                    return
                }
                downloading = true
                verified = false
                canceled = false
                worker.execute {
                    val outcome = runCatching { download(call) }
                    activity.runOnUiThread {
                        downloading = false
                        if (closed) return@runOnUiThread
                        verified = outcome.isSuccess && !canceled
                        if (!verified) apk.delete()
                        if (canceled) result.error("canceled", null, null)
                        else outcome.fold({ result.success(null) }, {
                            result.error("download_failed", null, null)
                        })
                    }
                }
            }
            "cancel" -> {
                canceled = true
                result.success(null)
            }
            "install" -> {
                try {
                    require(verified && apk.isFile && permissionResult == null)
                    if (Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
                        permissionResult = result
                        activity.startActivityForResult(Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:${activity.packageName}"),
                        ), PERMISSION_REQUEST)
                    } else {
                        install(result)
                    }
                } catch (error: Exception) {
                    permissionResult = null
                    result.error("installer_failed", null, null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun <T> Result<T>.deliver(result: MethodChannel.Result) {
        activity.runOnUiThread {
            if (!closed) fold({ result.success(it) }, {
                result.error("check_failed", null, null)
            })
        }
    }

    private fun readIndex(url: String): String = fetch(url, false) { connection ->
        val output = ByteArrayOutputStream()
        connection.inputStream.use { input ->
            val buffer = ByteArray(4096)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                require(output.size() + count <= MAX_INDEX_BYTES)
                output.write(buffer, 0, count)
            }
        }
        output.toByteArray().decodeToString(throwOnInvalidSequence = true)
    }

    private fun download(call: MethodCall) {
        val url = requireNotNull(call.argument<String>("url"))
        val size = requireNotNull(call.argument<Number>("size")).toLong()
        val expectedCode = requireNotNull(call.argument<Number>("versionCode")).toLong()
        val expectedDigest = requireNotNull(call.argument<String>("sha256"))
        require(size in 1..MAX_APK_BYTES && expectedDigest.matches(Regex("[a-f0-9]{64}")))
        require(expectedCode > versionCode(installed()))
        require(directory.isDirectory || directory.mkdirs())
        apk.delete()
        val digest = MessageDigest.getInstance("SHA-256")
        try {
            fetch(url, true) { connection ->
                connection.inputStream.use { input ->
                    partial.outputStream().buffered().use { output ->
                        val buffer = ByteArray(65536)
                        var written = 0L
                        var lastPercent = -1
                        while (true) {
                            ensureActive()
                            val count = input.read(buffer)
                            if (count < 0) break
                            written += count
                            require(written <= size)
                            output.write(buffer, 0, count)
                            digest.update(buffer, 0, count)
                            val percent = (written * 100 / size).toInt()
                            if (percent != lastPercent) {
                                lastPercent = percent
                                activity.runOnUiThread {
                                    if (!closed && !canceled) {
                                        channel.invokeMethod("progress", percent)
                                    }
                                }
                            }
                        }
                        require(written == size)
                    }
                }
            }
            require(digest.digest().joinToString("") { "%02x".format(it.toInt() and 255) } == expectedDigest)
            val candidate = requireNotNull(activity.packageManager.getPackageArchiveInfo(
                partial.absolutePath, signingFlags,
            ))
            val current = installed()
            require(candidate.packageName == activity.packageName)
            require(versionCode(candidate) == expectedCode && expectedCode > versionCode(current))
            val signers = certificates(current)
            require(signers.isNotEmpty() && certificates(candidate) == signers)
            ensureActive()
            require(partial.renameTo(apk))
        } finally {
            partial.delete()
        }
    }

    private var permissionResult: MethodChannel.Result? = null

    fun onPermissionReturn() {
        val result = permissionResult ?: return
        permissionResult = null
        install(result)
    }

    private fun install(result: MethodChannel.Result) {
        try {
            require(verified && apk.isFile)
            if (Build.VERSION.SDK_INT >= 26 && !activity.packageManager.canRequestPackageInstalls()) {
                result.success("denied")
                return
            }
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", apk)
            activity.startActivity(Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            })
            result.success("opened")
        } catch (error: Exception) {
            result.error("installer_failed", null, null)
        }
    }

    companion object {
        const val PERMISSION_REQUEST = 7644
    }

    private fun ensureActive() {
        if (canceled || closed) throw InterruptedIOException()
    }

    private fun <T> fetch(source: String, asset: Boolean, read: (HttpsURLConnection) -> T): T {
        var uri = URI(source)
        val assetHosts = setOf(
            "github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com",
        )
        val indexHosts = assetHosts + "raw.githubusercontent.com"
        repeat(6) {
            if (asset) ensureActive()
            require(uri.scheme == "https" && uri.host in (if (asset) assetHosts else indexHosts))
            require(uri.userInfo == null && uri.fragment == null && uri.port in listOf(-1, 443))
            val connection = uri.toURL().openConnection() as HttpsURLConnection
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 5000
                connection.readTimeout = if (asset) 12000 else 5000
                connection.useCaches = false
                when (connection.responseCode) {
                    200 -> return read(connection)
                    301, 302, 303, 307, 308 ->
                        uri = uri.resolve(requireNotNull(connection.getHeaderField("Location")))
                    else -> error("GitHub request failed")
                }
            } finally {
                connection.disconnect()
            }
        }
        error("Too many redirects")
    }

    @Suppress("DEPRECATION")
    private val signingFlags: Int
        get() = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
            else PackageManager.GET_SIGNATURES

    @Suppress("DEPRECATION")
    private fun installed(): PackageInfo =
        activity.packageManager.getPackageInfo(activity.packageName, signingFlags)

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()

    @Suppress("DEPRECATION")
    private fun certificates(info: PackageInfo): Set<String> =
        (if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners
            else info.signatures).orEmpty().map { it.toCharsString() }.toSet()

    fun close() {
        closed = true
        canceled = true
        channel.setMethodCallHandler(null)
        worker.shutdownNow()
    }
}
