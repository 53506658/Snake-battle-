import 'package:flutter/material.dart';
import 'admob_ads_service.dart';

/// Base Ad Service - Abstract class for ad implementations
abstract class BaseAdService {
  Future<void> initialize();
  void showBannerAd(BuildContext context);
  Widget buildBannerAd(BuildContext context) => const SizedBox.shrink();
  void showInterstitialAd();
  Future<bool> showRewardedAd();
  void dispose();
}

typedef AdAudioCallback = void Function();

/// No Ads Implementation - Used in Debug build
class NoAdService extends BaseAdService {
  static final NoAdService _instance = NoAdService._internal();

  factory NoAdService() {
    return _instance;
  }

  NoAdService._internal();

  @override
  Future<void> initialize() async {
    print('✓ No Ads Service Initialized (Debug Build)');
  }

  @override
  void showBannerAd(BuildContext context) {
    print('Banner ad not shown (Debug Build)');
  }

  @override
  void showInterstitialAd() {
    print('Interstitial ad not shown (Debug Build)');
  }

  @override
  Future<bool> showRewardedAd() async {
    debugPrint('Rewarded ad not shown: no live ad provider is configured.');
    return false;
  }

  @override
  void dispose() {}
}

/// Singleton Pattern for Ad Service
class AdService {
  static final AdService _instance = AdService._internal();
  BaseAdService _adService = NoAdService();
  AdAudioCallback? _onAdOpened;
  AdAudioCallback? _onAdClosed;
  bool _isAdOpen = false;

  factory AdService() {
    return _instance;
  }

  AdService._internal();

  static AdService get instance => _instance;

  /// Initialize with the appropriate ad service
  /// This will be overridden in platform-specific implementations
  Future<void> initialize() async {
    // Select ad provider via compile-time define AD_PROVIDER:
    // Use --dart-define=AD_PROVIDER=admob or yandex
    const provider =
        String.fromEnvironment('AD_PROVIDER', defaultValue: 'admob');
    if (provider == 'admob') {
      // Yandex demand is configured as an AdMob mediation adapter in the
      // Android `admob` flavor. Do not route to the old placeholder service.
      _adService = AdMobAdService();
    } else {
      if (provider == 'yandex') {
        debugPrint(
          'Direct Yandex provider is not enabled. Use AD_PROVIDER=admob '
          'with the Android admob flavor to use Yandex mediation.',
        );
      }
      _adService = NoAdService();
    }
    await _adService.initialize();
  }

  /// Set custom ad service
  void setAdService(BaseAdService service) {
    _adService = service;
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

  void showBannerAd(BuildContext context) {
    _adService.showBannerAd(context);
  }

  Widget buildBannerAd(BuildContext context) =>
      _adService.buildBannerAd(context);

  void showInterstitialAd() {
    _adService.showInterstitialAd();
  }

  Future<bool> showRewardedAd() => _adService.showRewardedAd();

  void dispose() {
    _adService.dispose();
  }
}
