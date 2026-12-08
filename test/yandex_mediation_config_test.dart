import 'package:flutter_test/flutter_test.dart';
import 'package:snake_battle/yandex_mediation_config.dart';

void main() {
  test('all Yandex placement IDs match the user's dashboard', () {
    expect(YandexMediationConfig.appId, '20277709');
    expect(YandexMediationConfig.bannerAdUnitId, 'R-M-20277709-2');
    expect(YandexMediationConfig.interstitialAdUnitId, 'R-M-20277709-3');
    expect(YandexMediationConfig.rewardedAdUnitId, 'R-M-20277709-4');
    expect(YandexMediationConfig.appOpenAdUnitId, 'R-M-20277709-5');
    expect(YandexMediationConfig.feedAdUnitId, 'R-M-20277709-6');
  });
}
