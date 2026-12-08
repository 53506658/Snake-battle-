class YandexMediationConfig {
  YandexMediationConfig._();

  static const appOpenAdUnitId = 'R-M-20277709-5';
  static const bannerAdUnitId = 'R-M-20277709-2';
  static const interstitialAdUnitId = 'R-M-20277709-3';
  static const rewardedAdUnitId = 'R-M-20277709-4';
  static const nativeAdUnitId = 'R-M-20277709-6';

  static const appOpenAdapterClass = 'com.admob.mobileads.YandexAppOpen';
  static const bannerAdapterClass = 'com.admob.mobileads.YandexBanner';
  static const interstitialAdapterClass =
      'com.admob.mobileads.YandexInterstitial';
  static const rewardedAdapterClass = 'com.admob.mobileads.YandexRewarded';

  static const customEventAdapterClasses = {
    'app_open': appOpenAdapterClass,
    'banner': bannerAdapterClass,
    'interstitial': interstitialAdapterClass,
    'rewarded': rewardedAdapterClass,
  };

  static const customEventParameters = {
    'app_open': '{"adUnitId":"R-M-20277709-5"}',
    'banner': '{"adUnitId":"R-M-20277709-2","adWidth":"320","adHeight":"50"}',
    'interstitial': '{"adUnitId":"R-M-20277709-3"}',
    'rewarded': '{"adUnitId":"R-M-20277709-4"}',
  };
}
