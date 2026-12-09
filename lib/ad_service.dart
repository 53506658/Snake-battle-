import 'dart:async';

import 'package:flutter/material.dart';

import 'ad_consent_manager.dart';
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
  final ValueNotifier<int> _providerVersion = ValueNotifier<int>(0);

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
    // AdMob is the production mediation manager. Yandex is connected to
    // AdMob as a custom-event network, so every request goes through one
    // mediation waterfall and can fall back to another demand source.
    const provider = String.fromEnvironment(
      'AD_PROVIDER',
      defaultValue: 'admob',
    );
    if (provider == 'yandex') {
      // Direct Yandex Mobile Ads is not gated by Google's UMP flow.
      _adService = YandexAdService();
    } else if (provider == 'admob') {
      // Google UMP consent is required only for Google Mobile Ads requests.
      if (!await AdConsentManager.requestConsent()) {
        debugPrint('[Ads] AdMob startup skipped: UMP does not allow ad requests.');
        _adService = NoAdService();
        _providerVersion.value++;
        return;
      }
      _adService = AdMobAdService();
    } else {
      _adService = NoAdService();
    }
    await _adService.initialize();
    _providerVersion.value++;
  }

  void disableAds() {
    _adService.dispose();
    _adService = NoAdService();
    _initialization = null;
    _providerVersion.value++;
    notifyAdClosed();
  }

  void setAdService(BaseAdService service) {
    _adService.dispose();
    _adService = service;
    _initialization = null;
    _providerVersion.value++;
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

  Future<bool> _ensureProviderReady() async {
    // AdMob is gated by Google UMP; direct Yandex is deliberately independent.
    try {
      await initialize();
      return _adService is! NoAdService;
    } catch (error, stackTrace) {
      debugPrint('[Ads] Provider startup failed: $error\\n$stackTrace');
      return false;
    }
  }

  void showBannerAd(BuildContext context) {
    unawaited(() async {
      if (!context.mounted || !await _ensureProviderReady()) return;
      if (context.mounted) _adService.showBannerAd(context);
    }());
  }

  Widget buildBannerAd(BuildContext context) {
    // The game screen can be built before asynchronous provider initialization
    // completes. Rebuild this subtree when the real provider replaces NoAdService.
    return ValueListenableBuilder<int>(
      valueListenable: _providerVersion,
      builder: (context, version, child) =>
          _adService.buildBannerAd(context),
    );
  }

  void showInterstitialAd() {
    unawaited(() async {
      if (await _ensureProviderReady()) _adService.showInterstitialAd();
    }());
  }

  Future<bool> showRewardedAd() async {
    if (!await _ensureProviderReady()) return false;
    return _adService.showRewardedAd();
  }

  void dispose() => _adService.dispose();
}
