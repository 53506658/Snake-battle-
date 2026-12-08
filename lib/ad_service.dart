import 'package:flutter/material.dart';

import 'admob_ads_service.dart';
import 'yandex_ads_service.dart';

abstract class BaseAdService {
  Future<void> initialize();
  void showBannerAd(BuildContext context);
  Widget buildBannerAd(BuildContext context) => const SizedBox.shrink();
  void showInterstitialAd();
  Future<bool> showRewardedAd();
  void dispose();
}

typedef AdAudioCallback = void Function();

class NoAdService extends BaseAdService {
  static final NoAdService _instance = NoAdService._internal();
  factory NoAdService() => _instance;
  NoAdService._internal();

  @override
  Future<void> initialize() async {
    debugPrint('No Ads Service Initialized');
  }

  @override
  void showBannerAd(BuildContext context) {
    debugPrint('Banner ad not shown: no provider selected.');
  }

  @override
  void showInterstitialAd() {
    debugPrint('Interstitial ad not shown: no provider selected.');
  }

  @override
  Future<bool> showRewardedAd() async {
    debugPrint('Rewarded ad not shown: no provider selected.');
    return false;
  }

  @override
  void dispose() {}
}

class AdService {
  static final AdService _instance = AdService._internal();
  BaseAdService _adService = NoAdService();
  AdAudioCallback? _onAdOpened;
  AdAudioCallback? _onAdClosed;
  bool _isAdOpen = false;
  Future<void>? _initialization;

  factory AdService() => _instance;
  AdService._internal();
  static AdService get instance => _instance;

  Future<void> initialize() async {
    final existing = _initialization;
    if (existing != null) return existing;

    final initialization = _initializeSelectedProvider();
    _initialization = initialization;
    try {
      await initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initializeSelectedProvider() async {
    // Yandex is the default production provider for the Russia release.
    // AdMob remains available with --dart-define=AD_PROVIDER=admob.
    const provider = String.fromEnvironment(
      'AD_PROVIDER',
      defaultValue: 'yandex',
    );
    if (provider == 'yandex') {
      _adService = YandexAdService();
    } else if (provider == 'admob') {
      _adService = AdMobAdService();
    } else {
      _adService = NoAdService();
    }
    await _adService.initialize();
  }

  void disableAds() {
    _adService.dispose();
    _adService = NoAdService();
    _initialization = null;
    notifyAdClosed();
  }

  void setAdService(BaseAdService service) {
    _adService.dispose();
    _adService = service;
    _initialization = null;
  }

  void setAdAudioCallbacks({
    required AdAudioCallback onAdOpened,
    required AdAudioCallback onAdClosed,
  }) {
    _onAdOpened = onAdOpened;
    _onAdClosed = onAdClosed;
  }

  void clearAdAudioCallbacks() {
    _onAdOpened = null;
    _onAdClosed = null;
    notifyAdClosed();
  }

  void notifyAdOpened() {
    if (_isAdOpen) return;
    _isAdOpen = true;
    _onAdOpened?.call();
  }

  void notifyAdClosed() {
    if (!_isAdOpen) return;
    _isAdOpen = false;
    _onAdClosed?.call();
  }

  void showBannerAd(BuildContext context) => _adService.showBannerAd(context);
  Widget buildBannerAd(BuildContext context) => _adService.buildBannerAd(context);
  void showInterstitialAd() => _adService.showInterstitialAd();
  Future<bool> showRewardedAd() => _adService.showRewardedAd();

  void dispose() => _adService.dispose();
}
