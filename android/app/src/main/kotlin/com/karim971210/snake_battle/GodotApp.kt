package com.karim971210.snake_battle

import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup
import android.widget.FrameLayout
import com.google.android.gms.ads.AdRequest
import com.google.android.gms.ads.AdSize
import com.google.android.gms.ads.AdView
import com.google.android.gms.ads.MobileAds
import org.godotengine.godot.GodotActivity

class GodotApp : GodotActivity() {
    private var battleBanner: AdView? = null

    override fun getCommandLine(): MutableList<String> {
        val args = super.getCommandLine().toMutableList()
        val color = intent.getLongExtra("battle_skin_color", 0xFF4CAF50L)
        val rgb = color.toInt() and 0x00FFFFFF
        val background = intent.getStringExtra("battle_background_id") ?: "forest"
        args.add("--")
        args.add("skin_color=#%06X".format(rgb))
        args.add("background=$background")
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
            addBattleBanner()
        }
    }

    private fun addBattleBanner() {
        val content = findViewById<FrameLayout>(android.R.id.content) ?: return
        val banner = AdView(this)
        val density = resources.displayMetrics.density
        val widthDp = (resources.displayMetrics.widthPixels / density).toInt()
        banner.adUnitId = getString(R.string.banner_ad_unit_id)
        banner.setAdSize(AdSize.getInlineAdaptiveBannerAdSize(widthDp, 40))
        val params = FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            (40 * density).toInt(),
            Gravity.TOP or Gravity.CENTER_HORIZONTAL
        )
        content.addView(banner, params)
        battleBanner = banner
        MobileAds.initialize(this) {
            banner.loadAd(AdRequest.Builder().build())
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
        battleBanner?.destroy()
        battleBanner = null
        super.onDestroy()
    }
}
