package com.yerdema.dijitaldunyam

import android.os.Build
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// A FragmentActivity: the app lock's fingerprint dialog (local_auth) needs it.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // App lock: no app snapshot in the recent apps view while it is on
        // (lib/features/app_lock/data/recents_privacy.dart). Android 13+;
        // older versions keep the snapshot.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yerdema.dijitaldunyam/privacy")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setRecentsHidden" -> {
                        val hidden = call.arguments as? Boolean ?: false
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            setRecentsScreenshotEnabled(!hidden)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
