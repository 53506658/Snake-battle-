import 'package:flutter_test/flutter_test.dart';
import 'package:snake_battle/admob_ads_service.dart';

void main() {
  test('AdMob app and ad unit IDs match the configured release account', () {
    expect(AdMobAdService.appId, 'ca-app-pub-1727125738804934~8565035006');
    expect(
      AdMobAdService.appOpenAdUnitId,
      'ca-app-pub-1727125738804934/8884599206',
    );
    expect(
      AdMobAdService.bannerAdUnitId,
      'ca-app-pub-1727125738804934/1437801137',
    );
    expect(
      AdMobAdService.nativeAdUnitId,
      'ca-app-pub-1727125738804934/1549481772',
    );
    expect(
      AdMobAdService.interstitialAdUnitId,
      'ca-app-pub-1727125738804934/9863086065',
    );
    expect(
      AdMobAdService.rewardedAdUnitId,
      'ca-app-pub-1727125738804934/7232606183',
    );
  });
}
