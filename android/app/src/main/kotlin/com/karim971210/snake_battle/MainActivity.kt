package com.karim971210.snake_battle

import android.content.Intent
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingGodotResult: MethodChannel.Result? = null
    private val godotRequestCode = 4821

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == godotRequestCode) {
            val preferences = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            // The explicit defeat marker is a fallback if an Android/Godot
            // shutdown path changes the Activity result before delivery.
            val persistedDefeat = preferences.getBoolean("flutter.sb_battle_game_over_confirmed", false)
            val gameOverConfirmed = resultCode == RESULT_OK || persistedDefeat
            Log.i("MainActivity", "Godot result received: request=$requestCode result=$resultCode persistedDefeat=$persistedDefeat confirmed=$gameOverConfirmed")
            if (!gameOverConfirmed) {
                // A real Back/ordinary exit must not leave stale recovery state.
                preferences.edit()
                    .putBoolean("flutter.sb_resume_battle_arena", false)
                    .putBoolean("flutter.sb_battle_game_over_confirmed", false)
                    .apply()
            }
            pendingGodotResult?.success(gameOverConfirmed)
            pendingGodotResult = null
        }
    }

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
                            putExtra("battle_dragon_stage", call.argument<Int>("dragonStage") ?: 1)
                            putExtra("battle_dragon_challenge", call.argument<Int>("dragonChallenge") ?: 1)
                            putExtra("battle_dragon_difficulty", call.argument<Int>("dragonDifficulty") ?: 1)
                            putExtra("battle_dragon_biome", call.argument<Int>("dragonBiome") ?: 0)
                            putExtra("battle_dragon_map_style", call.argument<Int>("dragonMapStyle") ?: 0)
                            putExtra("battle_dragon_enemy_speed", call.argument<Double>("dragonEnemySpeed") ?: 0.55)
                            putExtra("battle_dragon_player_speed", call.argument<Double>("dragonPlayerSpeed") ?: 1.0)
                            putExtra("battle_dragon_aggression", call.argument<Double>("dragonAggression") ?: 1.0)
                            putExtra("battle_dragon_enemy_count", call.argument<Int>("dragonEnemyCount") ?: 7)
                            putExtra("battle_dragon_obstacle_count", call.argument<Int>("dragonObstacleCount") ?: 0)
                            putExtra("battle_dragon_food_count", call.argument<Int>("dragonFoodCount") ?: 90)
                            putExtra("battle_dragon_enemy_size", call.argument<Int>("dragonEnemySize") ?: 7)
                            putExtra("battle_dragon_objective", call.argument<Int>("dragonObjective") ?: 1)
                            putExtra("battle_dragon_target_points", call.argument<Int>("dragonTargetPoints") ?: 500)
                            putExtra("battle_dragon_target_kills", call.argument<Int>("dragonTargetKills") ?: 3)
                            putExtra("battle_dragon_target_food", call.argument<Int>("dragonTargetFood") ?: 5)
                            putExtra("battle_dragon_survive_seconds", call.argument<Int>("dragonSurviveSeconds") ?: 45)
                            putExtra("battle_dragon_target_length", call.argument<Int>("dragonTargetLength") ?: 12)
                            putExtra("battle_dragon_player_lives", call.argument<Int>("dragonPlayerLives") ?: 3)
                            putExtra("battle_dragon_seed", call.argument<Int>("dragonSeed") ?: 104729)
                            putExtra("battle_dragon_stage_mode", call.argument<Boolean>("dragonStageMode") ?: false)

                        }
                        if (pendingGodotResult != null) {
                            result.error("GODOT_ALREADY_RUNNING", "A Battle session is already active.", null)
                            return@setMethodCallHandler
                        }
                        pendingGodotResult = result
                        startActivityForResult(intent, godotRequestCode)
                    } catch (error: Exception) {
                        pendingGodotResult = null
                        result.error("GODOT_LAUNCH_FAILED", error.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
