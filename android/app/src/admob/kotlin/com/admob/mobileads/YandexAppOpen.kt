package com.admob.mobileads

import android.app.Activity
import android.content.Context
import com.google.android.gms.ads.AdError
import com.google.android.gms.ads.VersionInfo
import com.google.android.gms.ads.mediation.Adapter
import com.google.android.gms.ads.mediation.InitializationCompleteCallback
import com.google.android.gms.ads.mediation.MediationAdLoadCallback
import com.google.android.gms.ads.mediation.MediationAppOpenAd
import com.google.android.gms.ads.mediation.MediationAppOpenAdCallback
import com.google.android.gms.ads.mediation.MediationAppOpenAdConfiguration
import com.google.android.gms.ads.mediation.MediationConfiguration
import com.yandex.mobile.ads.appopenad.AppOpenAd
import com.yandex.mobile.ads.appopenad.AppOpenAdEventListener
import com.yandex.mobile.ads.appopenad.AppOpenAdLoadListener
import com.yandex.mobile.ads.appopenad.AppOpenAdLoader
import com.yandex.mobile.ads.common.AdRequest
import com.yandex.mobile.ads.common.AdRequestError
import com.yandex.mobile.ads.common.InitializationListener
import com.yandex.mobile.ads.common.YandexAds
import org.json.JSONException
import org.json.JSONObject

class YandexAppOpen : Adapter(), MediationAppOpenAd, AppOpenAdLoadListener {
    private var adLoader: AppOpenAdLoader? = null
    private var appOpenAd: AppOpenAd? = null
    private var loadCallback:
        MediationAdLoadCallback<MediationAppOpenAd, MediationAppOpenAdCallback>? =
        null
    private var appOpenAdCallback: MediationAppOpenAdCallback? = null

    override fun initialize(
        context: Context,
        callback: InitializationCompleteCallback,
        configurations: List<MediationConfiguration>,
    ) {
        YandexAds.initialize(
            context,
            InitializationListener { callback.onInitializationSucceeded() },
        )
    }

    override fun loadAppOpenAd(
        configuration: MediationAppOpenAdConfiguration,
        callback: MediationAdLoadCallback<
            MediationAppOpenAd,
            MediationAppOpenAdCallback,
        >,
    ) {
        loadCallback = callback
        val rawParameters = configuration.serverParameters.getString("parameter")
        if (rawParameters.isNullOrBlank()) {
            failLoad(callback, "Missing Yandex custom event parameters.")
            return
        }

        val parameters = try {
            JSONObject(rawParameters)
        } catch (error: JSONException) {
            failLoad(callback, "Invalid Yandex custom event parameters: ${error.message}")
            return
        }
        val adUnitId = parameters.optString("adUnitId")
        if (adUnitId.isBlank()) {
            failLoad(callback, "Yandex custom event parameters require adUnitId.")
            return
        }

        val loader = AppOpenAdLoader(configuration.context)
        adLoader = loader
        loader.loadAd(AdRequest.Builder(adUnitId).build(), this)
    }

    override fun onAdLoaded(ad: AppOpenAd) {
        val callback = loadCallback ?: return
        loadCallback = null
        appOpenAd = ad
        appOpenAdCallback = callback.onSuccess(this)
    }

    override fun onAdFailedToLoad(error: AdRequestError) {
        val callback = loadCallback ?: return
        loadCallback = null
        callback.onFailure(
            AdError(error.code, error.description, "com.yandex.mobile.ads"),
        )
    }

    override fun showAd(context: Context) {
        val ad = appOpenAd
        val activity = context as? Activity
        val callback = appOpenAdCallback
        if (ad == null || activity == null || callback == null) {
            callback?.onAdFailedToShow(
                AdError(
                    0,
                    "Yandex App Open ad is not ready or requires an Activity.",
                    "com.admob.mobileads.YandexAppOpen",
                ),
            )
            return
        }

        ad.setAdEventListener(
            object : AppOpenAdEventListener {
                override fun onAdShown() {
                    callback.onAdOpened()
                }

                override fun onAdFailedToShow(error: com.yandex.mobile.ads.common.AdError) {
                    callback.onAdFailedToShow(
                        AdError(
                            0,
                            error.description,
                            "com.yandex.mobile.ads",
                        ),
                    )
                }

                override fun onAdDismissed() {
                    callback.onAdClosed()
                    appOpenAd = null
                    appOpenAdCallback = null
                }

                override fun onAdClicked() {
                    callback.reportAdClicked()
                }

                override fun onAdImpression(
                    impressionData: com.yandex.mobile.ads.common.ImpressionData?,
                ) {
                    callback.reportAdImpression()
                }
            },
        )
        ad.show(activity)
    }

    override fun getSDKVersionInfo() = VersionInfo(7, 18, 7)
    override fun getVersionInfo() = VersionInfo(7, 18, 7)

    private fun failLoad(
        callback: MediationAdLoadCallback<
            MediationAppOpenAd,
            MediationAppOpenAdCallback,
        >,
        message: String,
    ) {
        loadCallback = null
        callback.onFailure(AdError(1, message, "com.admob.mobileads.YandexAppOpen"))
    }
}
