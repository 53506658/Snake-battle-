import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_consent_manager.dart';
import 'admob_ads_service.dart';
import 'yandex_ads_service.dart';

abstract class BaseAdService {
  Future<void> initialize();
  void showBannerAd(BuildContext context);
  Widget buildBannerAd(BuildContext context) => const SizedBox.shrink();
  Future<bool> showRewardedAd();
  Future<bool> showNoAdsRewardedAd();
  Future<void> waitForAppOpenToFinish();
  void setGameplayActive(bool active) {}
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


  @override
  Future<bool> showRewardedAd() async {
    debugPrint('Rewarded ad not shown: no provider selected.');
    return false;
  }

  @override
  Future<bool> showNoAdsRewardedAd() async => false;

  @override
  Future<void> waitForAppOpenToFinish() async {}

  @override
  void dispose() {}
}

class AdService {
  static final AdService _instance = AdService._internal();
  BaseAdService _adService = NoAdService();
  AdAudioCallback? _onAdOpened;
  AdAudioCallback? _onAdClosed;
  bool _isAdOpen = false;
  bool _gameplayActive = false;
  Future<void>? _initialization;
  final ValueNotifier<int> _providerVersion = ValueNotifier<int>(0);
  static const String _adFreeUntilKey = 'snake_battle_ad_free_until_ms';
  DateTime? _adFreeUntil;
  bool _adFreeStateLoaded = false;
  Timer? _adFreeExpiryTimer;
  BuildContext? _bannerContext;

  factory AdService() => _instance;
  AdService._internal();
  static AdService get instance => _instance;

  bool get isAdFreeActive =>
      _adFreeUntil != null && _adFreeUntil!.isAfter(DateTime.now());

  bool get canRequestAds => _adService is! NoAdService;

  Future<void> _loadAdFreeState() async {
    if (_adFreeStateLoaded) return;
    _adFreeStateLoaded = true;
    try {
      final preferences = await SharedPreferences.getInstance();
      final timestamp = preferences.getInt(_adFreeUntilKey);
      if (timestamp != null) {
        final until = DateTime.fromMillisecondsSinceEpoch(timestamp);
        if (until.isAfter(DateTime.now())) {
          _adFreeUntil = until;
          _scheduleAdFreeExpiry();
        } else {
          await preferences.remove(_adFreeUntilKey);
        }
      }
    } catch (error, stackTrace) {
      debugPrint('[Ads] Could not restore ad-free time: $error\\n$stackTrace');
    }
  }

  Future<bool> activateAdFreeForOneHour() async {
    await _loadAdFreeState();
    final until = DateTime.now().add(const Duration(hours: 1));
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setInt(
        _adFreeUntilKey,
        until.millisecondsSinceEpoch,
      );
      if (!saved) {
        debugPrint('[Ads] Ad-free entitlement was not saved; not activating.');
        return false;
      }
    } catch (error, stackTrace) {
      debugPrint('[Ads] Could not persist ad-free time: $error\\n$stackTrace');
      return false;
    }
    _adFreeUntil = until;
    _scheduleAdFreeExpiry();
    debugPrint('[Ads] One-hour ad-free session activated until $_adFreeUntil');
    return true;
  }

  void _scheduleAdFreeExpiry() {
    _adFreeExpiryTimer?.cancel();
    final until = _adFreeUntil;
    if (until == null) return;
    final remaining = until.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _expireAdFreeAccess();
      return;
    }
    _adFreeExpiryTimer = Timer(remaining, _expireAdFreeAccess);
  }

  void _expireAdFreeAccess() {
    if (isAdFreeActive) {
      _scheduleAdFreeExpiry();
      return;
    }
    _adFreeUntil = null;
    _adFreeExpiryTimer?.cancel();
    unawaited(SharedPreferences.getInstance().then((preferences) => preferences.remove(_adFreeUntilKey)));
    debugPrint('[Ads] One-hour ad-free session expired.');
    final bannerContext = _bannerContext;
    if (bannerContext != null && bannerContext.mounted) {
      debugPrint('[Ads] Restoring banner after ad-free expiry.');
      showBannerAd(bannerContext);
    } else {
      debugPrint('[Ads] Banner restore skipped: gameplay context is not mounted.');
    }
  }

  Future<void> initialize() async {
    final existing = _initialization;
    if (existing != null) return existing;

    final initialization = () async {
      await _loadAdFreeState();
      await _initializeSelectedProvider();
    }();
    _initialization = initialization;
    try {
      await initialization;
    } catch (_) {
      _initialization = null;
      rethrow;
    }
  }

  Future<void> _initializeSelectedProvider() async {
    // The Android product flavor selects the provider. A dart-define can
    // explicitly override it for diagnostic or custom release builds.
    var provider = const String.fromEnvironment(
      'AD_PROVIDER',
      defaultValue: 'auto',
    );
    if (provider == 'auto') {
      try {
        provider = await const MethodChannel('snake_battle/ad_config')
                .invokeMethod<String>('getAdProvider') ??
            'admob';
      } catch (error) {
        debugPrint('[Ads] Could not read Android flavor; defaulting to AdMob: $error');
        provider = 'admob';
      }
    }
    debugPrint('[Ads] Selected provider: $provider');
    if (provider == 'yandex') {
      // Direct Yandex Mobile Ads is not gated by Google's UMP flow.
      _adService = YandexAdService();
      await _adService.initialize();
    } else if (provider == 'admob') {
      // UMP controls Google requests only. If Google consent is unavailable
      // or AdMob cannot initialize, keep ads available through direct Yandex.
      // Never let an unanswered UMP flow block ad startup indefinitely.
      // A timeout is treated as no Google consent and routes to privacy-limited
      // Yandex requests; it does not grant consent to either network.
      final canUseAdMob = await AdConsentManager.requestConsent().timeout(
        const Duration(seconds: 8),
        onTimeout: () {
          debugPrint('[Ads] Google UMP timed out; switching to Yandex.');
          return false;
        },
      );
      if (!canUseAdMob) {
        debugPrint('[Ads] AdMob requests unavailable under UMP; activating direct Yandex provider.');
        await _activateYandexProvider('UMP does not allow AdMob requests');
      } else {
        try {
          _adService = AdMobAdService();
          await _adService.initialize();
        } catch (error, stackTrace) {
          debugPrint('[Ads] AdMob initialization failed; activating Yandex provider: $error\\n$stackTrace');
          await _activateYandexProvider('AdMob initialization failed');
        }
      }
    } else {
      _adService = NoAdService();
    }
    // Preserve the current screen state even when ad SDK initialization
    // finishes after gameplay has already started.
    _adService.setGameplayActive(_gameplayActive);
    _providerVersion.value++;
  }

  Future<void> _activateYandexProvider(String reason) async {
    debugPrint('[Ads] Starting direct Yandex fallback: $reason.');
    final yandex = YandexAdService();
    yandex.setGameplayActive(_gameplayActive);
    try {
      await yandex.initialize();
      _adService = yandex;
      debugPrint('[Ads] Direct Yandex provider is ready.');
    } catch (error, stackTrace) {
      yandex.dispose();
      _adService = NoAdService();
      debugPrint('[Ads] Direct Yandex fallback initialization failed: $error\\n$stackTrace');
    }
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
    if (!context.mounted) {
      debugPrint('[Ads] Banner request skipped: context is not mounted.');
      return;
    }
    _bannerContext = context;
    // The one-hour reward suppresses automatic fullscreen App Open ads only.
    // Banner inventory remains visible during the entitlement.
    debugPrint('[Ads] Banner request started.');
    unawaited(() async {
      if (!context.mounted || !await _ensureProviderReady()) {
        debugPrint('[Ads] Banner request aborted: context unmounted or provider unavailable.');
        return;
      }
      if (context.mounted) {
        debugPrint('[Ads] Forwarding banner request to selected provider.');
        _adService.showBannerAd(context);
      }
    }());
  }

  Widget buildBannerAd(BuildContext context) {
    // Never hide the banner for the one-hour App Open suppression reward.
    return ValueListenableBuilder<int>(
      valueListenable: _providerVersion,
      builder: (context, version, child) => _adService.buildBannerAd(context),
    );
  }



  Future<bool> showRewardedAd() async {
    if (!await _ensureProviderReady()) return false;
    return _adService.showRewardedAd();
  }

  Future<bool> showNoAdsRewardedAd() async {
    if (isAdFreeActive || !await _ensureProviderReady()) return false;
    return _adService.showNoAdsRewardedAd();
  }

  void setGameplayActive(bool active) {
    _gameplayActive = active;
    _adService.setGameplayActive(active);
  }

  Future<void> waitForAppOpenToFinish() async {
    await _ensureProviderReady();
    await _adService.waitForAppOpenToFinish();
  }

  void dispose() {
    _adFreeExpiryTimer?.cancel();
    _bannerContext = null;
    _adService.dispose();
  }
}
