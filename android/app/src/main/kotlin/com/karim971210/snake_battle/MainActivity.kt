package com.karim971210.snake_battle

import android.content.Intent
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
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "snake_battle/godot"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "launchBattle" -> {
                    try {
                        val intent = Intent(this, GodotApp::class.java).apply {
                            putExtra("battle_skin_id", call.argument<String>("skinId") ?: "default")
                            putExtra("battle_skin_color", call.argument<Long>("skinColor") ?: 0xFF4CAF50L)
                            putExtra("battle_background_id", call.argument<String>("backgroundId") ?: "forest")
                            putExtra("battle_dragon_id", call.argument<String>("dragonId") ?: "wyvern")
                            putExtra("battle_music_id", call.argument<String>("musicId") ?: "dragon_dance")
                            putExtra("battle_world_id", call.argument<String>("worldId") ?: "tropical_forest")
                            putExtra("battle_sound_enabled", call.argument<Boolean>("soundEnabled") ?: true)
                            putExtra("battle_ad_allowed", call.argument<Boolean>("adAllowed") ?: false)
                            putExtra("battle_extra_lives", call.argument<Int>("extraLives") ?: 0)
                        }
                        startActivity(intent)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("GODOT_LAUNCH_FAILED", error.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
