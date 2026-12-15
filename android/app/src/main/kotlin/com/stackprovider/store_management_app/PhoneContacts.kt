package com.stackprovider.store_management_app

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.provider.ContactsContract.CommonDataKinds.Phone
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

/**
 * Native half of "number from the phone's contacts" on the party form
 * (lib/core/phone_contacts.dart). Asks for the contacts permission the first
 * time, then answers every name and number; the app searches them itself.
 * Nothing is kept and nothing leaves the phone.
 */
class PhoneContacts(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private var waiting: MethodChannel.Result? = null

    init {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "all") return result.notImplemented()
        if (ContextCompat.checkSelfPermission(activity, Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED) {
            return read(result)
        }
        // A second ask while the first is open answers the first as refused.
        waiting?.error("NO_PERMISSION", null, null)
        waiting = result
        ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.READ_CONTACTS), PERMISSION_REQUEST)
    }

    /** From MainActivity, for every permission answer. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != PERMISSION_REQUEST) return
        val result = waiting ?: return
        waiting = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) read(result) else result.error("NO_PERMISSION", null, null)
    }

    /** Off the main thread: a phone can hold thousands. */
    private fun read(result: MethodChannel.Result) {
        thread {
            val answer = runCatching {
                val contacts = mutableListOf<Map<String, String>>()
                activity.contentResolver.query(
                    Phone.CONTENT_URI,
                    arrayOf(Phone.DISPLAY_NAME, Phone.NUMBER),
                    null,
                    null,
                    "${Phone.DISPLAY_NAME} COLLATE NOCASE",
                )?.use { rows ->
                    while (rows.moveToNext()) {
                        val number = rows.getString(1) ?: continue
                        contacts.add(mapOf("name" to (rows.getString(0) ?: number), "phone" to number))
                    }
                }
                contacts
            }
            activity.runOnUiThread {
                answer.fold({ result.success(it) }, { result.error("READ_FAILED", it.message, null) })
            }
        }
    }

    companion object {
        private const val CHANNEL = "mystore/contacts"
        private const val PERMISSION_REQUEST = 7302
    }
}
