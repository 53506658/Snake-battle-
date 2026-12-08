import 'gamedistribution_ads_stub.dart'
    if (dart.library.js_interop) 'gamedistribution_ads_web.dart'
    as implementation;

Future<void> initialize() => implementation.initialize();

Future<void> showInterstitialAd() => implementation.showInterstitialAd();

Future<bool> showRewardedAd() => implementation.showRewardedAd();
