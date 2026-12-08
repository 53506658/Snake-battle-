import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:snake_battle/yandex_mediation_config.dart';

void main() {
  test('Yandex placements map to their AdMob custom event adapters', () {
    expect(YandexMediationConfig.appOpenAdUnitId, 'R-M-20277709-5');
    expect(YandexMediationConfig.bannerAdUnitId, 'R-M-20277709-2');
    expect(YandexMediationConfig.interstitialAdUnitId, 'R-M-20277709-3');
    expect(YandexMediationConfig.rewardedAdUnitId, 'R-M-20277709-4');
    expect(YandexMediationConfig.nativeAdUnitId, 'R-M-20277709-6');

    expect(YandexMediationConfig.customEventAdapterClasses, {
      'app_open': 'com.admob.mobileads.YandexAppOpen',
      'banner': 'com.admob.mobileads.YandexBanner',
      'interstitial': 'com.admob.mobileads.YandexInterstitial',
      'rewarded': 'com.admob.mobileads.YandexRewarded',
    });
  });

  test('Each custom event parameter uses its matching Yandex placement', () {
    expect(
      jsonDecode(YandexMediationConfig.customEventParameters['app_open']!),
      {'adUnitId': 'R-M-20277709-5'},
    );
    expect(jsonDecode(YandexMediationConfig.customEventParameters['banner']!), {
      'adUnitId': 'R-M-20277709-2',
      'adWidth': '320',
      'adHeight': '50',
    });
    expect(
      jsonDecode(YandexMediationConfig.customEventParameters['interstitial']!),
      {'adUnitId': 'R-M-20277709-3'},
    );
    expect(
      jsonDecode(YandexMediationConfig.customEventParameters['rewarded']!),
      {'adUnitId': 'R-M-20277709-4'},
    );
  });
}
