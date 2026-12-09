package com.stackprovider.store_management_app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Native half of "send the memo on WhatsApp" (lib/core/share/whatsapp.dart):
 * opens the customer's chat in WhatsApp or WhatsApp Business with the memo
 * PDF already attached, so the seller only taps Send.
 *
 * The chat is picked with WhatsApp's `jid` extra, which WhatsApp honours but
 * does not document. Where a WhatsApp ignores it, WhatsApp asks which chat to
 * send to, which is the same as sharing the file by hand.
 */
class WhatsAppShare(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "apps" -> result.success(PACKAGES.filter { installed(it) })
            "sendFile" -> result.success(
                sendFile(
                    File(call.argument<String>("path")!!),
                    call.argument<String>("number"),
                    call.argument<String>("package")!!,
                )
            )
            else -> result.notImplemented()
        }
    }

    private fun installed(name: String): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.packageManager.getPackageInfo(name, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            activity.packageManager.getPackageInfo(name, 0)
        }
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    /** [number] is the full international number in digits ("8801711223344"). */
    private fun sendFile(file: File, number: String?, app: String): Boolean {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", file)
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "application/pdf"
            setPackage(app)
            putExtra(Intent.EXTRA_STREAM, uri)
            if (number != null) putExtra("jid", "$number@s.whatsapp.net")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        return try {
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    companion object {
        private const val CHANNEL = "mystore/whatsapp"
        private val PACKAGES = listOf("com.whatsapp", "com.whatsapp.w4b")
    }
}
