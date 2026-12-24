package com.karim971210.snake_battle

import android.app.Activity
import android.os.Bundle
import android.util.Log
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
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
        return args
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent.getBooleanExtra("battle_ad_allowed", false) &&
            BuildConfig.AD_TYPE.lowercase() != "none") {
            // Wait until Godot has attached its rendering view, then place the
            // ad in the window-level overlay so it cannot inherit a bottom
            // position from the game content layout.
            window.decorView.post { addBattleBanner() }
        }
    }

    private fun addBattleBanner() {
        if (battleBanner != null) return
        val decor = window.decorView as? ViewGroup ?: return
        val density = resources.displayMetrics.density
        val widthDp = (resources.displayMetrics.widthPixels / density).toInt()

        val overlay = FrameLayout(this)
        overlay.setBackgroundColor(android.graphics.Color.TRANSPARENT)
        overlay.clipChildren = false
        overlay.clipToPadding = false
        val overlayParams = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            (40 * density).toInt(),
            Gravity.TOP or Gravity.CENTER_HORIZONTAL
        )
        overlayParams.topMargin = 0
        decor.addView(overlay, overlayParams)
        overlay.elevation = 10000f
        overlay.bringToFront()
        bannerContainer = overlay

        val banner = AdView(this)
        banner.adUnitId = getString(R.string.banner_ad_unit_id)
        banner.setAdSize(AdSize.getInlineAdaptiveBannerAdSize(widthDp, 40))
        banner.adListener = object : AdListener() {
            override fun onAdFailedToLoad(error: LoadAdError) {
                Log.w("GodotApp", "AdMob Battle banner failed: $error")
                if (BuildConfig.ENABLE_YANDEX && !isFinishing) {
                    if (battleBanner === banner) battleBanner = null
                    overlay.removeView(banner)
                    banner.destroy()
                    showYandexBannerFallback(overlay, widthDp)
                }
            }
        }
        val bannerParams = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            (40 * density).toInt(),
            Gravity.TOP or Gravity.CENTER_HORIZONTAL
        )
        overlay.addView(banner, bannerParams)
        banner.bringToFront()
        battleBanner = banner

        MobileAds.initialize(this) {
            runOnUiThread {
                if (!isFinishing && battleBanner === banner) {
                    banner.loadAd(AdRequest.Builder().build())
                }
            }
        }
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
        destroyYandexBannerFallback()
        battleBanner?.destroy()
        battleBanner = null
        bannerContainer?.let { (it.parent as? ViewGroup)?.removeView(it) }
        bannerContainer = null
        super.onDestroy()
    }
}
