package com.karim971210.snake_battle

import android.app.Activity
import android.graphics.Bitmap
import android.graphics.Color
import android.view.PixelCopy
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Gravity
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.ImageView
import com.google.android.gms.ads.AdListener
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.LoadAdError
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.MobileAds
import org.godotengine.godot.GodotActivity

class GodotApp : GodotActivity() {
    private var battleBanner: AdView? = null
    private var bannerContainer: FrameLayout? = null
    private var battleBannerLoadTimeout: Runnable? = null
    private var yandexFallbackStarted = false
    private var transitionOverlay: ImageView? = null
    private val transitionHandler = Handler(Looper.getMainLooper())
    private var transitionStartedAt = 0L
    private val transitionCheck = object : Runnable {
        override fun run() {
            checkForRenderedBattleFrame()
        }
    }

    override fun getCommandLine(): MutableList<String> {
        val args = super.getCommandLine().toMutableList()
        val color = intent.getLongExtra("battle_skin_color", 0xFF4CAF50L)
        val rgb = color.toInt() and 0x00FFFFFF
        val background = intent.getStringExtra("battle_background_id") ?: "forest"
        args.add("--")
        args.add("skin_color=#%06X".format(rgb))
        args.add("background=$background")
        val worldId = intent.getStringExtra("battle_world_id") ?: "tropical_forest"
        args.add("world_id=$worldId")
        val dragonId = intent.getStringExtra("battle_dragon_id") ?: "wyvern"
        args.add("dragon_id=$dragonId")
        val musicId = intent.getStringExtra("battle_music_id") ?: "dragon_dance"
        args.add("music_id=$musicId")
        val soundEnabled = intent.getBooleanExtra("battle_sound_enabled", true)
        args.add("sound_enabled=" + if (soundEnabled) "1" else "0")
        val extraLives = intent.getIntExtra("battle_extra_lives", 0)
        args.add("extra_lives=$extraLives")
        args.add("dragon_stage=" + intent.getIntExtra("battle_dragon_stage", 1))
        args.add("dragon_challenge=" + intent.getIntExtra("battle_dragon_challenge", 1))
        args.add("dragon_difficulty=" + intent.getIntExtra("battle_dragon_difficulty", 1))
        args.add("dragon_biome=" + intent.getIntExtra("battle_dragon_biome", 0))
        args.add("dragon_map_style=" + intent.getIntExtra("battle_dragon_map_style", 0))
        args.add("dragon_enemy_speed=" + intent.getDoubleExtra("battle_dragon_enemy_speed", 0.55))
        args.add("dragon_player_speed=" + intent.getDoubleExtra("battle_dragon_player_speed", 1.0))
        args.add("dragon_aggression=" + intent.getDoubleExtra("battle_dragon_aggression", 1.0))
        args.add("dragon_enemy_count=" + intent.getIntExtra("battle_dragon_enemy_count", 7))
        args.add("dragon_obstacle_count=" + intent.getIntExtra("battle_dragon_obstacle_count", 0))
        args.add("dragon_food_count=" + intent.getIntExtra("battle_dragon_food_count", 90))
        args.add("dragon_enemy_size=" + intent.getIntExtra("battle_dragon_enemy_size", 7))
        args.add("dragon_objective=" + intent.getIntExtra("battle_dragon_objective", 1))
        args.add("dragon_target_points=" + intent.getIntExtra("battle_dragon_target_points", 500))
        args.add("dragon_target_kills=" + intent.getIntExtra("battle_dragon_target_kills", 3))
        args.add("dragon_target_food=" + intent.getIntExtra("battle_dragon_target_food", 5))
        args.add("dragon_survive_seconds=" + intent.getIntExtra("battle_dragon_survive_seconds", 45))
        args.add("dragon_target_length=" + intent.getIntExtra("battle_dragon_target_length", 12))
        args.add("dragon_player_lives=" + intent.getIntExtra("battle_dragon_player_lives", 3))
        args.add("dragon_seed=" + intent.getIntExtra("battle_dragon_seed", 104729))
        args.add("dragon_stage_mode=" + (if (intent.getBooleanExtra("battle_dragon_stage_mode", false)) "1" else "0"))

        return args
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Only an explicit game-over signal from Battle may return RESULT_OK.
        // Back, renderer failures, and unexpected closes remain canceled.
        setResult(Activity.RESULT_CANCELED)
        // Clear the defeat marker only for a brand-new Battle launch.
        // Android may recreate this Activity after process/configuration recovery;
        // never erase a result that was already persisted by the game-over handoff.
        if (savedInstanceState == null) {
            getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
                .edit()
                .putBoolean("flutter.sb_battle_game_over_confirmed", false)
                .commit()
        }
        // Keep the original Snake Battle background visible while Godot starts.
        // The overlay is removed only after PixelCopy detects a rendered battle frame.
        window.decorView.post { showBattleTransitionBackground() }
        if (intent.getBooleanExtra("battle_ad_allowed", false) &&
            BuildConfig.AD_TYPE.lowercase() != "none") {
            // Wait until Godot has attached its rendering view, then place the
            // ad in the window-level overlay so it cannot inherit a bottom
            // position from the game content layout.
            window.decorView.post { addBattleBanner() }
        }
    }

    // Show the same selected Snake Battle cosmetic background used by the
    // original game while the native Godot activity initializes its renderer.
    // PixelCopy removes this overlay after a real battle frame has been rendered.
    private fun showBattleTransitionBackground() {
        val decor = window.decorView as? ViewGroup ?: return
        val backgroundFile = when (intent.getStringExtra("battle_background_id") ?: "forest") {
            "desert" -> "2.jpg"
            "city" -> "3.jpg"
            "night" -> "4.jpg"
            "space" -> "5.jpg"
            "ocean" -> "6.jpg"
            else -> "1.jpg"
        }
        try {
            val bitmap = assets.open("assets/background/$backgroundFile").use {
                android.graphics.BitmapFactory.decodeStream(it)
            } ?: return
            val overlay = ImageView(this).apply {
                setImageBitmap(bitmap)
                scaleType = ImageView.ScaleType.CENTER_CROP
                setBackgroundColor(Color.BLACK)
                contentDescription = null
                isClickable = false
                isFocusable = false
                elevation = 20000f
            }
            decor.addView(
                overlay,
                ViewGroup.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT
                )
            )
            overlay.bringToFront()
            transitionOverlay = overlay
            transitionStartedAt = android.os.SystemClock.elapsedRealtime()
            transitionHandler.postDelayed(transitionCheck, 180L)
        } catch (error: Exception) {
            Log.w("GodotApp", "Could not show battle transition background", error)
        }
    }

    private fun checkForRenderedBattleFrame() {
        val overlay = transitionOverlay ?: run {
            return
        }
        val elapsed = android.os.SystemClock.elapsedRealtime() - transitionStartedAt
        // Never leave a stale cover over a failed renderer indefinitely.
        if (elapsed >= 12000L) {
            removeBattleTransitionBackground()
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            if (elapsed >= 3500L) removeBattleTransitionBackground()
            else transitionHandler.postDelayed(transitionCheck, 180L)
            return
        }
        val decor = window.decorView
        val surface = findSurfaceView(decor)
        if (surface == null || surface.width <= 0 || surface.height <= 0 || !surface.holder.surface.isValid) {
            transitionHandler.postDelayed(transitionCheck, 180L)
            return
        }
        val sample = Bitmap.createBitmap(surface.width, surface.height, Bitmap.Config.ARGB_8888)
        try {
            PixelCopy.request(surface, sample, { result ->
                if (result == 0 && containsRenderedScene(sample)) {
                    removeBattleTransitionBackground()
                } else {
                    transitionHandler.postDelayed(transitionCheck, 180L)
                }
                sample.recycle()
            }, transitionHandler)
        } catch (error: Exception) {
            sample.recycle()
            Log.w("GodotApp", "Battle frame check failed", error)
            if (elapsed >= 3500L) removeBattleTransitionBackground()
            else transitionHandler.postDelayed(transitionCheck, 180L)
        }
    }

    private fun findSurfaceView(view: View): SurfaceView? {
        if (view is SurfaceView) return view
        if (view is ViewGroup) {
            for (index in 0 until view.childCount) {
                val found = findSurfaceView(view.getChildAt(index))
                if (found != null) return found
            }
        }
        return null
    }

    private fun containsRenderedScene(bitmap: Bitmap): Boolean {
        var visiblePixels = 0
        val total = 100
        for (row in 0 until 10) {
            for (column in 0 until 10) {
                val pixel = bitmap.getPixel(
                    (column * (bitmap.width - 1) / 9),
                    (row * (bitmap.height - 1) / 9)
                )
                val brightness = (Color.red(pixel) + Color.green(pixel) + Color.blue(pixel)) / 3
                if (brightness > 24) visiblePixels++
            }
        }
        return visiblePixels >= total / 8
    }

    private fun removeBattleTransitionBackground() {
        transitionHandler.removeCallbacks(transitionCheck)
        val overlay = transitionOverlay ?: return
        transitionOverlay = null
        overlay.animate().alpha(0f).setDuration(220L).withEndAction {
            (overlay.parent as? ViewGroup)?.removeView(overlay)
            (overlay.drawable as? android.graphics.drawable.BitmapDrawable)?.bitmap?.recycle()
        }.start()
    }

    // The in-game ad banner follows the selected Battle arena palette.
    // Keep this independent from battle_background_id: that legacy extra is
    // reserved for the existing transition artwork and its color treatment.
    private fun bannerBackgroundColor(): Int {
        return when (intent.getStringExtra("battle_world_id") ?: "tropical_forest") {
            "tropical_forest" -> Color.rgb(23, 107, 58)   // #176B3A
            "farm_village" -> Color.rgb(139, 99, 60)      // #8B633C
            "snowy_mountains" -> Color.rgb(82, 127, 158)  // #527F9E
            "river_waterfall" -> Color.rgb(36, 126, 155)  // #247E9B
            "bridges_dam" -> Color.rgb(104, 116, 122)     // #68747A
            "railway_tunnel" -> Color.rgb(117, 97, 75)    // #75614B
            "brazilian_wetlands" -> Color.rgb(71, 123, 54) // #477B36
            else -> Color.rgb(23, 107, 58)
        }
    }

    private fun addBattleBanner() {
        if (battleBanner != null) return
        val decor = window.decorView as? ViewGroup ?: return
        val density = resources.displayMetrics.density
        val widthDp = (resources.displayMetrics.widthPixels / density).toInt()

        val overlay = FrameLayout(this)
        overlay.setBackgroundColor(bannerBackgroundColor())
        overlay.clipChildren = false
        overlay.clipToPadding = false
        val bannerHeightDp = 40
        val bannerHeightPx = (bannerHeightDp * density).toInt()
        val overlayParams = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            bannerHeightPx,
            Gravity.TOP or Gravity.CENTER_HORIZONTAL
        )
        overlayParams.topMargin = 0
        decor.addView(overlay, overlayParams)
        overlay.elevation = 10000f
        overlay.bringToFront()
        bannerContainer = overlay

        val banner = AdView(this)
        // Apply the selected arena palette to the actual banner view as well as its container.
        banner.setBackgroundColor(bannerBackgroundColor())
        banner.adUnitId = getString(R.string.banner_ad_unit_id)
        banner.setAdSize(AdSize.getInlineAdaptiveBannerAdSize(widthDp, bannerHeightDp))
        banner.adListener = object : AdListener() {
            override fun onAdLoaded() {
                if (battleBanner !== banner || yandexFallbackStarted) {
                    banner.destroy()
                    return
                }
                battleBannerLoadTimeout?.let(transitionHandler::removeCallbacks)
                battleBannerLoadTimeout = null
                Log.i("GodotApp", "AdMob Battle gameplay banner loaded")
            }

            override fun onAdFailedToLoad(error: LoadAdError) {
                Log.w("GodotApp", "AdMob Battle banner failed: $error")
                if (battleBanner === banner) {
                    battleBanner = null
                    overlay.removeView(banner)
                    banner.destroy()
                    activateYandexBattleBannerFallback(overlay, widthDp)
                }
            }
        }
        val bannerParams = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            bannerHeightPx,
            Gravity.TOP or Gravity.CENTER_HORIZONTAL
        )
        overlay.addView(banner, bannerParams)
        banner.bringToFront()
        battleBanner = banner

        MobileAds.initialize(this) {
            runOnUiThread {
                if (!isFinishing && battleBanner === banner) {
                    battleBannerLoadTimeout?.let(transitionHandler::removeCallbacks)
                    val timeout = Runnable {
                        if (battleBanner === banner && !isFinishing) {
                            Log.w("GodotApp", "AdMob Battle banner timed out; switching to Yandex")
                            battleBanner = null
                            overlay.removeView(banner)
                            banner.destroy()
                            activateYandexBattleBannerFallback(overlay, widthDp)
                        }
                    }
                    battleBannerLoadTimeout = timeout
                    transitionHandler.postDelayed(timeout, 12000L)
                    banner.loadAd(AdRequest.Builder().build())
                }
            }
        }
    }

    private fun activateYandexBattleBannerFallback(container: FrameLayout, widthDp: Int) {
        if (yandexFallbackStarted || isFinishing || isDestroyed) return
        yandexFallbackStarted = true
        battleBannerLoadTimeout?.let(transitionHandler::removeCallbacks)
        battleBannerLoadTimeout = null
        showYandexBannerFallback(container, widthDp)
    }

    private fun showYandexBannerFallback(container: FrameLayout, widthDp: Int) {
        try {
            val fallback = Class.forName(
                "com.karim971210.snake_battle.YandexBattleBannerFallback"
            )
            fallback.getMethod(
                "show",
                Activity::class.java,
                FrameLayout::class.java,
                Integer.TYPE
            ).invoke(null, this, container, widthDp)
        } catch (error: Exception) {
            Log.w("GodotApp", "Yandex Battle banner fallback unavailable", error)
        }
    }

    private fun destroyYandexBannerFallback() {
        val container = bannerContainer ?: return
        try {
            val fallback = Class.forName(
                "com.karim971210.snake_battle.YandexBattleBannerFallback"
            )
            fallback.getMethod("destroy", FrameLayout::class.java).invoke(null, container)
        } catch (_: Exception) {
            // The Yandex fallback is not packaged in non-Yandex product flavors.
        }
    }

    private fun hasConfirmedBattleGameOver(): Boolean =
        getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
            .getBoolean("flutter.sb_battle_game_over_confirmed", false)

    // Godot may finish its Activity through its native quit lifecycle without
    // dispatching onBackPressed(). Resolve the result at the final Activity
    // finish boundary so a confirmed defeat always reaches MainActivity.
    override fun finish() {
        val confirmed = hasConfirmedBattleGameOver()
        setResult(if (confirmed) Activity.RESULT_OK else Activity.RESULT_CANCELED)
        Log.i("GodotApp", "finish(): confirmedBattleGameOver=$confirmed")
        super.finish()
    }

    override fun onBackPressed() {
        val preferences = getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE)
        if (hasConfirmedBattleGameOver()) {
            // Preserve the explicit defeat signal while Godot shuts down.
            setResult(Activity.RESULT_OK)
            Log.i("GodotApp", "Preserving confirmed Battle game-over result")
        } else {
            // A real user Back action is an ordinary exit, not a defeat.
            preferences.edit()
                .putBoolean("flutter.sb_resume_battle_arena", false)
                .putBoolean("flutter.sb_battle_game_over_confirmed", false)
                .apply()
            setResult(Activity.RESULT_CANCELED)
        }
        super.onBackPressed()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            bannerContainer?.bringToFront()
            battleBanner?.bringToFront()
        }
    }

    override fun onResume() {
        super.onResume()
        battleBanner?.resume()
    }

    override fun onPause() {
        battleBanner?.pause()
        super.onPause()
    }

    override fun onDestroy() {
        transitionHandler.removeCallbacks(transitionCheck)
        battleBannerLoadTimeout?.let(transitionHandler::removeCallbacks)
        battleBannerLoadTimeout = null
        transitionOverlay?.let { (it.parent as? ViewGroup)?.removeView(it) }
        transitionOverlay = null
        destroyYandexBannerFallback()
        battleBanner?.destroy()
        battleBanner = null
        bannerContainer?.let { (it.parent as? ViewGroup)?.removeView(it) }
        bannerContainer = null
        super.onDestroy()
    }
}
