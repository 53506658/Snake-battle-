package com.karim971210.snake_battle

import android.app.Activity
import android.util.Log
import android.view.Gravity
import android.view.ViewGroup
import android.widget.FrameLayout
import com.yandex.mobile.ads.banner.BannerAdEventListener
import com.yandex.mobile.ads.banner.BannerAdSize
import com.yandex.mobile.ads.banner.BannerAdView
import com.yandex.mobile.ads.common.AdRequest
import com.yandex.mobile.ads.common.AdRequestError
import com.yandex.mobile.ads.common.ImpressionData
import com.yandex.mobile.ads.common.YandexAds

/**
 * Native Yandex fallback used only by the Yandex product flavor.
 * Kept in the flavor source set so AdMob-only/no-ads variants do not need
 * the Yandex SDK classes on their compile classpath.
 */
object YandexBattleBannerFallback {
    private const val TAG = "YandexBattleBanner"
    private const val AD_UNIT_ID = "R-M-20277709-2"

    @JvmStatic
    fun show(activity: Activity, container: FrameLayout, widthDp: Int) {
        YandexAds.initialize(activity) {
            activity.runOnUiThread {
                if (activity.isFinishing || activity.isDestroyed || container.parent == null) {
                    return@runOnUiThread
                }
                if ((0 until container.childCount).any {
                        container.getChildAt(it) is BannerAdView
                    }) return@runOnUiThread

                val banner = BannerAdView(activity)
                banner.setAdSize(BannerAdSize.inline(activity, widthDp, 50))
                banner.setBannerAdEventListener(object : BannerAdEventListener {
                    override fun onAdLoaded() {
                        Log.i(TAG, "Yandex Battle banner loaded")
                    }

                    override fun onAdFailedToLoad(error: AdRequestError) {
                        Log.w(TAG, "Yandex Battle banner failed: ${error.description}")
                    }

                    override fun onAdClicked() = Unit

                    override fun onImpression(impressionData: ImpressionData?) = Unit
                })
                val heightPx = (50 * activity.resources.displayMetrics.density).toInt()
                // Yandex SDK 8 requires banner heights of at least 50 dp.
                container.layoutParams = container.layoutParams.apply {
                    height = heightPx
                }
                container.addView(
                    banner,
                    FrameLayout.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT,
                        heightPx,
                        Gravity.TOP or Gravity.CENTER_HORIZONTAL
                    )
                )
                banner.loadAd(AdRequest.Builder(AD_UNIT_ID).build())
            }
        }
    }

    @JvmStatic
    fun destroy(container: FrameLayout) {
        for (index in container.childCount - 1 downTo 0) {
            val child = container.getChildAt(index)
            if (child is BannerAdView) {
                child.destroy()
                container.removeView(child)
            }
        }
    }
}
