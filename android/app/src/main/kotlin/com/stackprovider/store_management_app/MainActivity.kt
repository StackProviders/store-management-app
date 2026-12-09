package com.stackprovider.store_management_app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// local_auth (biometric app lock) needs a FragmentActivity for its prompt.
class MainActivity : FlutterFragmentActivity() {
    private var printer: ReceiptPrinter? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        AppUpdater(this, messenger)
        ScanFeedback(messenger)
        printer = ReceiptPrinter(this, messenger)
        WhatsAppShare(this, messenger)
    }

    // The "Nearby devices" answer for the Bluetooth printer (Android 12+).
    @Deprecated("Deprecated in Java")
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        printer?.onPermissionResult(requestCode, grantResults)
    }
}
