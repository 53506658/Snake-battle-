import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'gamedistribution_ads.dart' as game_distribution_ads;

abstract class BaseAdService {
  Future<void> initialize();
  void showBannerAd(BuildContext context);
  Widget buildBannerAd(BuildContext context) => const SizedBox.shrink();
  Future<bool> showRewardedAd();
  Future<bool> showInterstitialAd();
  Future<bool> showNoAdsRewardedAd();
  Future<void> waitForAppOpenToFinish();
  void setGameplayActive(bool active) {}
  void dispose();
}

typedef AdAudioCallback = void Function();

class NoAdService extends BaseAdService {
  @override
  Future<void> initialize() async {}

  @override
  void showBannerAd(BuildContext context) {}

  @override
  Future<bool> showRewardedAd() async => false;

  @override
  Future<bool> showInterstitialAd() async => false;

  @override
  Future<bool> showNoAdsRewardedAd() async => false;

  @override
  Future<void> waitForAppOpenToFinish() async {}

  @override
  void dispose() {}
}

class GameDistributionAdService extends BaseAdService {
  @override
  Future<void> initialize() => game_distribution_ads.initialize();

  @override
  void showBannerAd(BuildContext context) {
    // GameDistribution's current HTML5 integration uses SDK-managed
    // interstitial and rewarded formats; no legacy banner slot is requested.
  }

  @override
  Future<bool> showRewardedAd() => _runAd(
        game_distribution_ads.showRewardedAd,
      );

  @override
  Future<bool> showInterstitialAd() => _runAd(
        game_distribution_ads.showInterstitialAd,
      );

  Future<bool> _runAd(Future<bool> Function() show) async {
    final service = AdService.instance;
    service.notifyAdOpened();
    try {
      return await show();
    } catch (error, stackTrace) {
      debugPrint('[GameDistribution] Ad request failed: $error\n$stackTrace');
      return false;
    } finally {
      service.notifyAdClosed();
    }
  }

  @override
  Future<bool> showNoAdsRewardedAd() async => false;

  @override
  Future<void> waitForAppOpenToFinish() async {}

  @override
  void setGameplayActive(bool active) {}

  @override
  void dispose() {}
}

class AdService {
  AdService._();
  static final AdService instance = AdService._();

  BaseAdService _adService = NoAdService();
  Future<void>? _initialization;
  AdAudioCallback? _onAdOpened;
  AdAudioCallback? _onAdClosed;
  bool _isAdOpen = false;
  bool _gameplayActive = false;
  final ValueNotifier<int> _providerVersion = ValueNotifier<int>(0);

  Future<void> initialize() async {
    final pending = _initialization;
    if (pending != null) return pending;
    final future = _initializeProvider();
    _initialization = future;
    try {
      await future;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initializeProvider() async {
    if (kIsWeb) {
      _adService = GameDistributionAdService();
      await _adService.initialize();
      debugPrint('[Ads] GameDistribution HTML5 SDK initialized.');
    } else {
      _adService = NoAdService();
      await _adService.initialize();
      debugPrint('[Ads] No mobile ad provider is configured in this web-only flavor.');
    }
    _adService.setGameplayActive(_gameplayActive);
    _providerVersion.value++;
  }

  Future<bool> _ensureProviderReady() async {
    try {
      await initialize();
      return _adService is GameDistributionAdService;
    } catch (error, stackTrace) {
      debugPrint('[Ads] GameDistribution provider unavailable: $error\n$stackTrace');
      return false;
    }
  }

  void showBannerAd(BuildContext context) {}

  Widget buildBannerAd(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _providerVersion,
      builder: (context, version, child) => _adService.buildBannerAd(context),
    );
  }

  Future<bool> showRewardedAd() async {
    if (!await _ensureProviderReady()) return false;
    return _adService.showRewardedAd();
  }

  Future<bool> showInterstitialAd() async {
    if (!await _ensureProviderReady()) return false;
    return _adService.showInterstitialAd();
  }

  void setGameplayActive(bool active) {
    _gameplayActive = active;
    _adService.setGameplayActive(active);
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

  Future<void> waitForAppOpenToFinish() async {}

  void dispose() {
    _adService.dispose();
    _initialization = null;
    _providerVersion.dispose();
  }
}
