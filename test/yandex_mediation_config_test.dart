import 'package:flutter_test/flutter_test.dart';
import 'package:snake_battle/yandex_mediation_config.dart';

void main() {
  test('Yandex placement IDs match the IDs confirmed for the app', () {
    expect(YandexMediationConfig.appId, '20277709');
    expect(YandexMediationConfig.appOpenAdUnitId, 'R-M-20277709-5');
    expect(YandexMediationConfig.rewardedAdUnitId, 'R-M-20277709-7');
    expect(YandexMediationConfig.feedAdUnitId, 'R-M-20277709-6');
  });

  test('Banner and interstitial IDs remain explicit pending dashboard check', () {
    expect(YandexMediationConfig.bannerAdUnitId, isNotEmpty);
    expect(YandexMediationConfig.interstitialAdUnitId, isNotEmpty);
  });
}
