package com.hocalist.app

import android.Manifest
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.PackageInfoCompat
import androidx.lifecycle.lifecycleScope
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class UpdateFileProvider : FileProvider()

@Suppress("DEPRECATION")
internal class WebsiteApkUpdates(private val activity: MainActivity) {
    private val testBuild = activity.packageName == "com.hocalist.app.jonsdev" &&
        activity.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
    private val updateFolder = File(activity.cacheDir, "apk-updates")
    private val apk = File(updateFolder, "hocalist-update.apk")
    private var readyToInstall = false
    private var download: Job? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "hocalist/website_updates").setMethodCallHandler { call, result ->
            if (!supported()) {
                result.success(null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "installedBuild" -> result.success(installedBuild())
                "download" -> {
                    val build = call.argument<Number>("build")?.toLong()
                    val bytes = call.argument<Number>("bytes")?.toLong()
                    val sha256 = call.argument<String>("sha256")
                    if (build == null || build <= installedBuild() || bytes == null ||
                        bytes !in 1..250_000_000L || sha256 == null ||
                        !sha256.matches(Regex("[0-9a-f]{64}")) || download?.isActive == true
                    ) {
                        result.error("invalid_update", null, null)
                    } else {
                        readyToInstall = false
                        download = activity.lifecycleScope.launch {
                            try {
                                withContext(Dispatchers.IO) { fetch(build, bytes, sha256) }
                                readyToInstall = true
                                result.success(true)
                            } catch (cancelled: CancellationException) {
                                throw cancelled
                            } catch (_: Exception) {
                                result.error("download_failed", null, null)
                            }
                        }
                    }
                }
                "install" -> startInstaller(result)
                "settings" -> {
                    if (!readyToInstall || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                        result.error("settings_unavailable", null, null)
                    } else {
                        open(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.fromParts("package", activity.packageName, null)), result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun supported(): Boolean = testBuild ||
        (activity.packageName == "com.hocalist.app" &&
            activity.packageManager.getInstallerPackageName(activity.packageName) != "com.android.vending" &&
            activity.packageManager.getPackageInfo(activity.packageName, PackageManager.GET_PERMISSIONS)
                .requestedPermissions?.contains(Manifest.permission.REQUEST_INSTALL_PACKAGES) == true)

    private fun installedBuild() = PackageInfoCompat.getLongVersionCode(
        activity.packageManager.getPackageInfo(activity.packageName, 0)
    )

    private fun startInstaller(result: MethodChannel.Result) {
        if (!readyToInstall || !apk.isFile) {
            result.error("update_unavailable", null, null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !activity.packageManager.canRequestPackageInstalls()
        ) {
            result.success(false)
            return
        }
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.apk_updates", apk)
        open(Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }, result)
    }

    private fun open(intent: Intent, result: MethodChannel.Result) {
        try {
            activity.startActivity(intent)
            result.success(true)
        } catch (_: Exception) {
            result.error("android_screen_unavailable", null, null)
        }
    }

    private suspend fun fetch(build: Long, bytes: Long, sha256: String) {
        if (!updateFolder.isDirectory && !updateFolder.mkdir()) throw IOException()
        val partial = File(updateFolder, "hocalist-update.part")
        try {
            val digest = MessageDigest.getInstance("SHA-256")
            var consumed = 0L
            val response = connectUpdate(build)
            try {
                response.inputStream.use { input ->
                    partial.outputStream().buffered().use { output ->
                        val buffer = ByteArray(65_536)
                        while (true) {
                            currentCoroutineContext().ensureActive()
                            val read = input.read(buffer)
                            if (read < 0) break
                            consumed += read
                            if (consumed > bytes) throw IOException()
                            digest.update(buffer, 0, read)
                            output.write(buffer, 0, read)
                        }
                    }
                }
            } finally {
                response.disconnect()
            }
            val actualHash = digest.digest().joinToString("") { "%02x".format(it) }
            if (consumed != bytes || actualHash != sha256) throw IOException()
            // Android needs the APK extension to inspect the archive.
            if (!partial.renameTo(apk)) throw IOException()
            val manager = activity.packageManager
            val archive = manager.getPackageArchiveInfo(apk.path, PackageManager.GET_SIGNATURES)
            val installed = manager.getPackageInfo(activity.packageName, PackageManager.GET_SIGNATURES)
            if (archive == null || archive.packageName != installed.packageName ||
                PackageInfoCompat.getLongVersionCode(archive) != build ||
                archive.signatures.isNullOrEmpty() ||
                archive.signatures?.toSet() != installed.signatures?.toSet()
            ) {
                apk.delete()
                throw IOException()
            }
        } finally {
            partial.delete()
        }
    }

    private fun connectUpdate(build: Long): HttpURLConnection {
        if (testBuild) return connect(URL("http://127.0.0.1:48915/hocalist-update-$build.apk"))
        // The website chooses the asset. The manifest still pins the exact bytes and build.
        return try {
            connect(URL("https://www.hocalist.com/download/android"))
        } catch (_: IOException) {
            // The versioned address also works if the website is temporarily unavailable.
            connect(URL("https://github.com/Hocalist/Hocalist/releases/download/marketplace-preview-$build/Hocalist-Android-Preview-$build.apk"))
        }
    }

    private fun connect(first: URL): HttpURLConnection {
        var url = first
        repeat(5) { hop ->
            val trusted = if (testBuild) {
                url.protocol == "http" && url.host == "127.0.0.1" && url.port == 48915
            } else {
                url.protocol == "https" && url.port == -1 && (
                    (hop == 0 && url.toExternalForm() == "https://www.hocalist.com/download/android") ||
                    url.host in setOf("github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com")
                )
            }
            if (!trusted || url.userInfo != null) throw IOException()
            val connection = (url.openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 15_000
                readTimeout = 25_000
            }
            try {
                val code = connection.responseCode
                if (code == 200) return connection
                val next = connection.getHeaderField("Location")
                if (code !in setOf(301, 302, 303, 307, 308) || next == null) throw IOException()
                url = URL(url, next)
            } catch (error: Exception) {
                connection.disconnect()
                throw error
            }
            connection.disconnect()
        }
        throw IOException()
    }
}
