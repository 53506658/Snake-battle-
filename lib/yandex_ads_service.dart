import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

import 'ad_service.dart';
import 'yandex_mediation_config.dart';

/// Direct Yandex Mobile Ads implementation using the official Flutter SDK.
class YandexAdService extends BaseAdService {
  static final YandexAdService _instance = YandexAdService._internal();
  factory YandexAdService() => _instance;
  YandexAdService._internal();

  static const String yandexAppId = '20277709';
  static const String bannerAdUnitId = YandexMediationConfig.bannerAdUnitId;
  static const String interstitialAdUnitId = YandexMediationConfig.interstitialAdUnitId;
  static const String rewardedAdUnitId = YandexMediationConfig.rewardedAdUnitId;

  static const Duration _retryDelay = Duration(seconds: 30);
  static const Duration _showTimeout = Duration(minutes: 2);

  Future<void>? _initialization;
  final ValueNotifier<BannerAd?> _visibleBanner = ValueNotifier(null);
  final InterstitialAdLoader _interstitialLoader = InterstitialAdLoader();
  final RewardedAdLoader _rewardedLoader = RewardedAdLoader();

  BannerAd? _banner;
  StreamSubscription<BannerAdLoadState>? _bannerStateSubscription;
  Timer? _bannerRetryTimer;
  Timer? _interstitialRetryTimer;
  Timer? _rewardedRetryTimer;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingBanner = false;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;
  Future<void>? _interstitialLoadFuture;
  Future<void>? _rewardedLoadFuture;
  bool _showingRewarded = false;

  @override
  Future<void> initialize() {
    if (kIsWeb) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      await YandexAds.initialize();
      debugPrint('[YandexAds] SDK initialized; app=$yandexAppId');
      unawaited(_loadInterstitial());
      unawaited(_loadRewarded());
    } catch (error, stackTrace) {
      _initialization = null;
      debugPrint('[YandexAds] SDK initialization failed: $error\n$stackTrace');
      rethrow;
    }
  }

  @override
  void showBannerAd(BuildContext context) {
    if (kIsWeb || _loadingBanner || _banner != null) return;
    unawaited(_loadBanner(context));
  }

  Future<void> _loadBanner(BuildContext context) async {
    if (_loadingBanner || _banner != null || !context.mounted) return;
    _loadingBanner = true;
    try {
      await initialize();
      if (!context.mounted) {
        _loadingBanner = false;
        return;
      }
      final width = MediaQuery.sizeOf(context).width.round();
      final banner = BannerAd(
        adSize: BannerAdSize.inline(width: width, maxHeight: 50),
      );
      _banner = banner;
      _bannerStateSubscription?.cancel();
      _bannerStateSubscription = banner.loadStateStream.listen((state) {
        if (state is BannerAdLoadStateLoaded) {
          _loadingBanner = false;
          _bannerRetryTimer?.cancel();
          _visibleBanner.value = banner;
          debugPrint('[YandexAds] Banner loaded: ${state.width}x${state.height}');
        } else if (state is BannerAdLoadStateError) {
          _loadingBanner = false;
          debugPrint('[YandexAds] Banner failed: ${state.error.code} ${state.error.description}');
          if (identical(_banner, banner)) {
            _banner = null;
            _visibleBanner.value = null;
          }
          banner.destroy();
          _scheduleBannerRetry(context);
        } else if (state is BannerAdLoadStateLoading) {
          debugPrint('[YandexAds] Banner loading');
        }
      });
      banner.load(AdRequest(adUnitId: bannerAdUnitId));
    } catch (error, stackTrace) {
      _loadingBanner = false;
      debugPrint('[YandexAds] Banner request failed: $error\n$stackTrace');
      _scheduleBannerRetry(context);
    }
  }

  void _scheduleBannerRetry(BuildContext context) {
    if (!context.mounted || _bannerRetryTimer?.isActive == true) return;
    _bannerRetryTimer = Timer(_retryDelay, () {
      if (context.mounted && _banner == null) unawaited(_loadBanner(context));
    });
  }

  @override
  Widget buildBannerAd(BuildContext context) {
    return ValueListenableBuilder<BannerAd?>(
      valueListenable: _visibleBanner,
      builder: (context, banner, child) {
        if (banner == null) return const SizedBox.shrink();
        return SizedBox(
          height: 50,
          width: double.infinity,
          child: Center(child: AdWidget(bannerAd: banner)),
        );
      },
    );
  }

  Future<void> _loadInterstitial() {
    if (kIsWeb || _interstitial != null) return Future<void>.value();
    return _interstitialLoadFuture ??= _performInterstitialLoad().whenComplete(() {
      _interstitialLoadFuture = null;
    });
  }

  Future<void> _performInterstitialLoad() async {
    if (_loadingInterstitial || _interstitial != null) return;
    _loadingInterstitial = true;
    try {
      _interstitial = await _interstitialLoader.loadAd(
        adRequest: AdRequest(adUnitId: interstitialAdUnitId),
      );
      _interstitialRetryTimer?.cancel();
      debugPrint('[YandexAds] Interstitial loaded');
    } on AdRequestError catch (error) {
      debugPrint('[YandexAds] Interstitial load failed: ${error.code} ${error.description}');
      _scheduleInterstitialRetry();
    } catch (error, stackTrace) {
      debugPrint('[YandexAds] Interstitial error: $error\n$stackTrace');
      _scheduleInterstitialRetry();
    } finally {
      _loadingInterstitial = false;
    }
  }

  void _scheduleInterstitialRetry() {
    if (_interstitialRetryTimer?.isActive == true) return;
    _interstitialRetryTimer = Timer(_retryDelay, () => unawaited(_loadInterstitial()));
  }

  @override
  void showInterstitialAd() {
    if (!kIsWeb) unawaited(_showInterstitial());
  }

  Future<void> _showInterstitial() async {
    try {
      await initialize();
      if (_interstitial == null) await _loadInterstitial();
      final ad = _interstitial;
      if (ad == null) {
        debugPrint('[YandexAds] Interstitial unavailable; skipped');
        return;
      }
      _interstitial = null;
      final dismissed = Completer<void>();
      var opened = false;
      void finish() {
        if (opened) {
          opened = false;
          AdService.instance.notifyAdClosed();
        }
        if (!dismissed.isCompleted) dismissed.complete();
      }
      ad.setAdEventListener(
        eventListener: InterstitialAdEventListener(
          onAdShown: () {
            opened = true;
            AdService.instance.notifyAdOpened();
          },
          onAdFailedToShow: (error) {
            debugPrint('[YandexAds] Interstitial show failed: ${error.description}');
            finish();
          },
          onAdDismissed: finish,
          onAdClicked: () => debugPrint('[YandexAds] Interstitial clicked'),
          onAdImpression: (_) => debugPrint('[YandexAds] Interstitial impression'),
        ),
      );
      try {
        await ad.show();
        await dismissed.future.timeout(_showTimeout);
      } finally {
        finish();
        ad.destroy();
        unawaited(_loadInterstitial());
      }
    } catch (error, stackTrace) {
      AdService.instance.notifyAdClosed();
      debugPrint('[YandexAds] Interstitial flow failed: $error\n$stackTrace');
    }
  }

  Future<void> _loadRewarded() {
    if (kIsWeb || _rewarded != null) return Future<void>.value();
    return _rewardedLoadFuture ??= _performRewardedLoad().whenComplete(() {
      _rewardedLoadFuture = null;
    });
  }

  Future<void> _performRewardedLoad() async {
    if (_loadingRewarded || _rewarded != null) return;
    _loadingRewarded = true;
    try {
      _rewarded = await _rewardedLoader.loadAd(
        adRequest: AdRequest(adUnitId: rewardedAdUnitId),
      );
      _rewardedRetryTimer?.cancel();
      debugPrint('[YandexAds] Rewarded loaded');
    } on AdRequestError catch (error) {
      debugPrint('[YandexAds] Rewarded load failed: ${error.code} ${error.description}');
      _scheduleRewardedRetry();
    } catch (error, stackTrace) {
      debugPrint('[YandexAds] Rewarded error: $error\n$stackTrace');
      _scheduleRewardedRetry();
    } finally {
      _loadingRewarded = false;
    }
  }

  void _scheduleRewardedRetry() {
    if (_rewardedRetryTimer?.isActive == true) return;
    _rewardedRetryTimer = Timer(_retryDelay, () => unawaited(_loadRewarded()));
  }

  @override
  Future<bool> showRewardedAd() async {
    if (kIsWeb || _showingRewarded) return false;
    _showingRewarded = true;
    try {
      await initialize();
      if (_rewarded == null) await _loadRewarded();
      final ad = _rewarded;
      if (ad == null) {
        debugPrint('[YandexAds] Rewarded unavailable; no reward granted');
        return false;
      }
      _rewarded = null;
      final dismissed = Completer<void>();
      var opened = false;
      var rewardEarned = false;
      void finish() {
        if (opened) {
          opened = false;
          AdService.instance.notifyAdClosed();
        }
        if (!dismissed.isCompleted) dismissed.complete();
      }
      ad.setAdEventListener(
        eventListener: RewardedAdEventListener(
          onAdShown: () {
            opened = true;
            AdService.instance.notifyAdOpened();
          },
          onAdFailedToShow: (error) {
            debugPrint('[YandexAds] Rewarded show failed: ${error.description}');
            finish();
          },
          onAdDismissed: finish,
          onAdClicked: () => debugPrint('[YandexAds] Rewarded clicked'),
          onAdImpression: (_) => debugPrint('[YandexAds] Rewarded impression'),
          onRewarded: (reward) {
            rewardEarned = true;
            debugPrint('[YandexAds] Reward earned: ${reward.amount} ${reward.type}');
          },
        ),
      );
      try {
        await ad.show();
        await dismissed.future.timeout(_showTimeout);
        return rewardEarned;
      } finally {
        finish();
        ad.destroy();
        unawaited(_loadRewarded());
      }
    } catch (error, stackTrace) {
      AdService.instance.notifyAdClosed();
      debugPrint('[YandexAds] Rewarded flow failed: $error\n$stackTrace');
      return false;
    } finally {
      _showingRewarded = false;
    }
  }

  @override
  void dispose() {
    _bannerRetryTimer?.cancel();
    _interstitialRetryTimer?.cancel();
    _rewardedRetryTimer?.cancel();
    _bannerStateSubscription?.cancel();
    _banner?.destroy();
    _banner = null;
    _visibleBanner.value = null;
    _visibleBanner.dispose();
    _interstitial?.destroy();
    _interstitial = null;
    _rewarded?.destroy();
    _rewarded = null;
  }
}
