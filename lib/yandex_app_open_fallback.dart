import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

import 'ad_service.dart';
import 'yandex_mediation_config.dart';

/// Direct Yandex App Open fallback for regions where AdMob has no fill.
/// Yandex App Open is not available as an AdMob Custom Event format.
class YandexAppOpenFallback {
  YandexAppOpenFallback._();

  static bool _isLoadingOrShowing = false;

  static Future<void> loadAndShow() async {
    if (kIsWeb || _isLoadingOrShowing || AdService.instance.isAdFreeActive) {
      return;
    }
    _isLoadingOrShowing = true;
    AppOpenAd? ad;
    var opened = false;
    final dismissed = Completer<void>();

    void finish() {
      if (opened) {
        opened = false;
        AdService.instance.notifyAdClosed();
      }
      if (!dismissed.isCompleted) dismissed.complete();
    }

    try {
      await YandexAds.initialize();
      ad = await AppOpenAdLoader().loadAd(
        adRequest: AdRequest(
          adUnitId: YandexMediationConfig.appOpenAdUnitId,
        ),
      );
      debugPrint('[YandexAdsFallback] App-open loaded after AdMob no-fill.');

      ad.setAdEventListener(
        eventListener: AppOpenAdEventListener(
          onAdShown: () {
            opened = true;
            AdService.instance.notifyAdOpened();
          },
          onAdFailedToShow: (error) {
            debugPrint('[YandexAdsFallback] App-open show failed: ${error.description}');
            finish();
          },
          onAdDismissed: finish,
          onAdClicked: () => debugPrint('[YandexAdsFallback] App-open clicked'),
          onAdImpression: (_) => debugPrint('[YandexAdsFallback] App-open impression'),
        ),
      );

      await ad.show();
      await dismissed.future.timeout(const Duration(minutes: 2));
    } on AdRequestError catch (error) {
      debugPrint('[YandexAdsFallback] App-open load failed: ${error.code} ${error.description}');
    } catch (error, stackTrace) {
      debugPrint('[YandexAdsFallback] App-open fallback failed: $error\n$stackTrace');
    } finally {
      finish();
      ad?.destroy();
      _isLoadingOrShowing = false;
    }
  }
}
