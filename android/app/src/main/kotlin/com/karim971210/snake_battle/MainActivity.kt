package com.karim971210.snake_battle

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "snake_battle/ad_config"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAdProvider" -> result.success(BuildConfig.AD_TYPE.lowercase())
                else -> result.notImplemented()
            }
        }
    }
}
