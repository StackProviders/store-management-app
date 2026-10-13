package com.stackprovider.store_management_app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// local_auth (biometric app lock) needs a FragmentActivity for its prompt.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AppUpdater(this, flutterEngine.dartExecutor.binaryMessenger)
        ScanFeedback(flutterEngine.dartExecutor.binaryMessenger)
    }
}
