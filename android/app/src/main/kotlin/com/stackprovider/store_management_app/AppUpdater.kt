package com.stackprovider.store_management_app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors

/**
 * Native half of the in-app updater (lib/core/update/app_updater.dart): checks
 * a downloaded APK and hands it to the system installer. Android itself still
 * refuses an update signed with a different key; [inspectApk] only lets the
 * app say so clearly instead of showing the installer's generic error.
 */
class AppUpdater(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installSource" -> result.success(installSource())
            "canInstallPackages" -> result.success(canInstallPackages())
            "openInstallSettings" -> result.success(openInstallSettings())
            "inspectApk" -> inBackground(result) { inspectApk(File(call.argument<String>("path")!!)) }
            "install" -> result.success(install(File(call.argument<String>("path")!!)))
            else -> result.notImplemented()
        }
    }

    /** Package that installed this app ("com.android.vending" = Play), or null for a sideload. */
    private fun installSource(): String? = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.packageManager.getInstallSourceInfo(activity.packageName).installingPackageName
        } else {
            @Suppress("DEPRECATION")
            activity.packageManager.getInstallerPackageName(activity.packageName)
        }
    } catch (_: Exception) {
        null
    }

    /** Android 8+ asks per app ("Install unknown apps"); older versions ask in the installer. */
    private fun canInstallPackages(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O || activity.packageManager.canRequestPackageInstalls()

    private fun openInstallSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            activity.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}"))
            )
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun inspectApk(file: File): Map<String, Any?> {
        val pm = activity.packageManager
        val archive = archiveInfo(pm, file.path)
        val installed = signerDigests(packageInfo(pm, activity.packageName))
        val incoming = archive?.let { signerDigests(it) }
        return mapOf(
            "sha256" to sha256(file),
            "packageName" to archive?.packageName,
            "versionCode" to archive?.let { versionCode(it) },
            "versionName" to archive?.versionName,
            // null = Android couldn't read the certificates; the installer still checks.
            "sameSigner" to if (installed == null || incoming == null) null else installed.intersect(incoming).isNotEmpty(),
        )
    }

    private fun install(file: File): Boolean {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            // The installer in a task of its own. Started plainly, it ran on
            // top of MainActivity in the app's own task, and the update kills
            // that task's process: on Android 13/14 (and Samsung's installer)
            // "App installed → Open" then brought that same task forward, with
            // the installer still on top of it, and the app never opened.
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error("UPDATER_FAILED", e.message, null) }
            }
        }
    }

    companion object {
        const val CHANNEL = "my_store/app_updater"

        private val signingFlag =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) PackageManager.GET_SIGNING_CERTIFICATES
            else @Suppress("DEPRECATION") PackageManager.GET_SIGNATURES

        private fun archiveInfo(pm: PackageManager, path: String): PackageInfo? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageArchiveInfo(path, PackageManager.PackageInfoFlags.of(signingFlag.toLong()))
            } else {
                pm.getPackageArchiveInfo(path, signingFlag)
            }

        private fun packageInfo(pm: PackageManager, name: String): PackageInfo =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(name, PackageManager.PackageInfoFlags.of(signingFlag.toLong()))
            } else {
                pm.getPackageInfo(name, signingFlag)
            }

        /** SHA-256 of each signing certificate (including rotated-from keys). */
        private fun signerDigests(info: PackageInfo): Set<String>? {
            val signatures: Array<Signature>? =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    info.signingInfo?.let { if (it.hasMultipleSigners()) it.apkContentsSigners else it.signingCertificateHistory }
                } else {
                    @Suppress("DEPRECATION")
                    info.signatures
                }
            if (signatures.isNullOrEmpty()) return null
            return signatures.map { hex(MessageDigest.getInstance("SHA-256").digest(it.toByteArray())) }.toSet()
        }

        private fun versionCode(info: PackageInfo): Long =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
            else @Suppress("DEPRECATION") info.versionCode.toLong()

        private fun sha256(file: File): String {
            val digest = MessageDigest.getInstance("SHA-256")
            file.inputStream().use { input ->
                val buffer = ByteArray(1 shl 16)
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    digest.update(buffer, 0, read)
                }
            }
            return hex(digest.digest())
        }

        private fun hex(bytes: ByteArray) = bytes.joinToString("") { "%02x".format(it) }
    }
}

/** Own subclass so the authority can't clash with a plugin's FileProvider. */
class UpdateFileProvider : FileProvider()
