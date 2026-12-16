import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

import 'ad_service.dart';
import 'yandex_mediation_config.dart';

/// Direct Yandex Mobile Ads implementation using the official Flutter SDK.
class YandexAdService extends BaseAdService with WidgetsBindingObserver {
  YandexAdService();

  static const String yandexAppId = YandexMediationConfig.appId;
  static const String appOpenAdUnitId = YandexMediationConfig.appOpenAdUnitId;
  static const String bannerAdUnitId = YandexMediationConfig.bannerAdUnitId;
  static const String interstitialAdUnitId = YandexMediationConfig.interstitialAdUnitId;
  static const String rewardedAdUnitId = YandexMediationConfig.rewardedAdUnitId;
  static const String noAdsRewardedAdUnitId = YandexMediationConfig.noAdsRewardedAdUnitId;

  static const Duration _retryDelay = Duration(seconds: 30);
  static const Duration _showTimeout = Duration(minutes: 2);
  static const Duration _minimumBackgroundDuration = Duration(minutes: 2);
  static const Duration _minimumAppOpenInterval = Duration(minutes: 2);

  Future<void>? _initialization;
  final ValueNotifier<BannerAd?> _visibleBanner = ValueNotifier(null);
  final InterstitialAdLoader _interstitialLoader = InterstitialAdLoader();
  final RewardedAdLoader _rewardedLoader = RewardedAdLoader();
  final RewardedAdLoader _noAdsRewardedLoader = RewardedAdLoader();
  final AppOpenAdLoader _appOpenLoader = AppOpenAdLoader();

  BannerAd? _banner;
  StreamSubscription<BannerAdLoadState>? _bannerStateSubscription;
  StreamSubscription<BannerAdEvent>? _bannerEventSubscription;
  Timer? _bannerRetryTimer;
  Timer? _bannerLoadTimeoutTimer;
  Timer? _interstitialRetryTimer;
  Timer? _rewardedRetryTimer;
  Timer? _noAdsRewardedRetryTimer;
  Timer? _appOpenRetryTimer;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  RewardedAd? _noAdsRewarded;
  AppOpenAd? _appOpenAd;
  bool _loadingBanner = false;
  bool _loadingInterstitial = false;
  bool _loadingRewarded = false;
  Future<void>? _interstitialLoadFuture;
  Future<void>? _rewardedLoadFuture;
  Future<void>? _noAdsRewardedLoadFuture;
  Future<void>? _appOpenLoadFuture;
  bool _showingRewarded = false;
  bool _showingFullscreenAd = false;
  bool _showingAppOpen = false;
  bool _appIsForeground = false;
  bool _gameplayActive = false;
  bool _shouldShowAppOpenWhenLoaded = false;
  DateTime? _backgroundedAt;
  DateTime? _lastAppOpenShownAt;

  @override
  Future<void> initialize() {
    if (kIsWeb) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      await YandexAds.initialize();
      // App-open and interstitial formats are intentionally disabled for the
      // AppGallery release. Only opt-in rewarded ads are preloaded.
      debugPrint('[YandexAds] SDK initialized; app=$yandexAppId');
      unawaited(_loadRewarded());
      unawaited(_loadNoAdsRewarded());
    } catch (error, stackTrace) {
      _initialization = null;
      debugPrint('[YandexAds] SDK initialization failed: $error\n$stackTrace');
      rethrow;
    }
  }

  @override
  void setGameplayActive(bool active) {
    _gameplayActive = active;
    if (active) _shouldShowAppOpenWhenLoaded = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // AppGallery build: app foreground/background transitions never show ads.
  }

  Future<void> _loadAppOpen() async {
    debugPrint('[YandexAds] App-open ads are disabled for AppGallery.');
  }

  Future<void> _performAppOpenLoad() async {
    if (_appOpenAd != null) return;
    try {
      _appOpenAd = await _appOpenLoader.loadAd(
        adRequest: AdRequest(adUnitId: appOpenAdUnitId),
      );
      _appOpenRetryTimer?.cancel();
      debugPrint('[YandexAds] App-open loaded');
      if (_appIsForeground && !_gameplayActive && _shouldShowAppOpenWhenLoaded) {
        _shouldShowAppOpenWhenLoaded = false;
        unawaited(_showAppOpen());
      }
    } on AdRequestError catch (error) {
      debugPrint('[YandexAds] App-open load failed: ${error.code} ${error.description}');
      _scheduleAppOpenRetry();
    } catch (error, stackTrace) {
      debugPrint('[YandexAds] App-open error: $error\n$stackTrace');
      _scheduleAppOpenRetry();
    }
  }

  void _scheduleAppOpenRetry() {
    if (_appOpenRetryTimer?.isActive == true) return;
    _appOpenRetryTimer = Timer(_retryDelay, () => unawaited(_loadAppOpen()));
  }

  Future<void> _showAppOpen() async {
    debugPrint('[YandexAds] App-open ads are disabled for AppGallery.');
  }

  @override
  void showBannerAd(BuildContext context) {
    if (kIsWeb || _loadingBanner || _banner != null) return;
    unawaited(_loadBanner(context));
  }

  Future<void> _loadBanner(BuildContext context) async {
    if (_loadingBanner || _banner != null || !context.mounted) return;
    _loadingBanner = true;
    BannerAd? banner;
    try {
      await initialize();
      if (!context.mounted) {
        _loadingBanner = false;
        return;
      }

      final width = MediaQuery.sizeOf(context).width.round();
      // Sticky banners are the Yandex-recommended format for games.
      banner = BannerAd(adSize: BannerAdSize.sticky(width: width));
      _banner = banner;

      await _bannerStateSubscription?.cancel();
      await _bannerEventSubscription?.cancel();
      _bannerStateSubscription = banner.loadStateStream.listen((state) {
        if (state is BannerAdLoadStateLoaded) {
          _loadingBanner = false;
          _bannerLoadTimeoutTimer?.cancel();
          _bannerRetryTimer?.cancel();
          debugPrint('[YandexAds] Banner loaded: ${state.width}x${state.height}');
        } else if (state is BannerAdLoadStateError) {
          _loadingBanner = false;
          _bannerLoadTimeoutTimer?.cancel();
          debugPrint('[YandexAds] Banner failed: ${state.error.code} ${state.error.description}');
          if (identical(_banner, banner)) {
            _banner = null;
            _visibleBanner.value = null;
          }
          _bannerEventSubscription?.cancel();
          _bannerEventSubscription = null;
          banner!.destroy();
          _scheduleBannerRetry(context);
        } else if (state is BannerAdLoadStateLoading) {
          debugPrint('[YandexAds] Banner loading');
        }
      });
      _bannerEventSubscription = banner.events.listen((event) {
        if (event is BannerAdImpressionEvent) {
          debugPrint('[YandexAds] Banner impression');
        } else if (event is BannerAdClickedEvent) {
          debugPrint('[YandexAds] Banner clicked');
        }
      });

      // Mount AdWidget before starting the native load request so the
      // platform view is already in the widget tree when the SDK loads.
      _visibleBanner.value = banner;
      await WidgetsBinding.instance.endOfFrame;
      if (!context.mounted || !identical(_banner, banner)) {
        _loadingBanner = false;
        return;
      }
      debugPrint('[YandexAds] Banner request started: width=$width, unit=$bannerAdUnitId');
      banner.load(AdRequest(adUnitId: bannerAdUnitId));
      // Some SDK/network failures may not emit a terminal load-state event.
      // Release the banner slot and retry instead of leaving it stuck forever.
      _bannerLoadTimeoutTimer?.cancel();
      _bannerLoadTimeoutTimer = Timer(const Duration(seconds: 15), () {
        if (_loadingBanner && identical(_banner, banner)) {
          debugPrint('[YandexAds] Banner load timed out; retrying.');
          _loadingBanner = false;
          _banner = null;
          _visibleBanner.value = null;
          unawaited(_bannerStateSubscription?.cancel());
          unawaited(_bannerEventSubscription?.cancel());
          _bannerEventSubscription = null;
          banner!.destroy();
          _scheduleBannerRetry(context);
        }
      });
    } catch (error, stackTrace) {
      _loadingBanner = false;
      _bannerLoadTimeoutTimer?.cancel();
      debugPrint('[YandexAds] Banner request failed: $error\n$stackTrace');
      if (banner != null) {
        if (identical(_banner, banner)) {
          _banner = null;
          _visibleBanner.value = null;
        }
        _bannerStateSubscription?.cancel();
        _bannerEventSubscription?.cancel();
        _bannerEventSubscription = null;
        banner.destroy();
      }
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

  Future<void> _loadInterstitial() async {
    debugPrint('[YandexAds] Interstitial loading is disabled for AppGallery.');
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
  Future<void> showInterstitialAd() async {
    // Intentionally disabled: no automatic fullscreen ads in AppGallery builds.
    debugPrint('[YandexAds] Interstitial disabled for AppGallery compliance.');
  }

  Future<void> _showInterstitial() async {
    debugPrint('[YandexAds] Automatic interstitials are disabled for AppGallery.');
  }

  @override
  Future<bool> showRewardedAd() async {
    if (kIsWeb || _showingRewarded || _showingFullscreenAd || _showingAppOpen) {
      debugPrint('[YandexAds] Rewarded skipped: another fullscreen ad is active.');
      return false;
    }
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
      _showingFullscreenAd = true;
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
        _showingFullscreenAd = false;
        unawaited(_loadRewarded());
      }
    } catch (error, stackTrace) {
      debugPrint('[YandexAds] Rewarded flow failed: $error\n$stackTrace');
      return false;
    } finally {
      _showingRewarded = false;
    }
  }


  Future<void> _loadNoAdsRewarded() {
    if (kIsWeb || _noAdsRewarded != null) return Future<void>.value();
    return _noAdsRewardedLoadFuture ??= _performNoAdsRewardedLoad().whenComplete(() { _noAdsRewardedLoadFuture = null; });
  }

  Future<void> _performNoAdsRewardedLoad() async {
    if (_noAdsRewarded != null) return;
    try {
      _noAdsRewarded = await _noAdsRewardedLoader.loadAd(adRequest: AdRequest(adUnitId: noAdsRewardedAdUnitId)).timeout(const Duration(seconds: 15));
      _noAdsRewardedRetryTimer?.cancel();
      debugPrint('[YandexAds] No-ads rewarded loaded');
    } on AdRequestError catch (error) {
      debugPrint('[YandexAds] No-ads rewarded load failed: ${error.code} ${error.description}');
      _scheduleNoAdsRewardedRetry();
    } catch (error, stackTrace) {
      debugPrint('[YandexAds] No-ads rewarded error: $error\\n$stackTrace');
      _scheduleNoAdsRewardedRetry();
    }
  }

  void _scheduleNoAdsRewardedRetry() {
    if (_noAdsRewardedRetryTimer?.isActive == true) return;
    _noAdsRewardedRetryTimer = Timer(_retryDelay, () => unawaited(_loadNoAdsRewarded()));
  }

  @override
  Future<void> waitForAppOpenToFinish() async {
    // No automatic App Open ad is used in this release.
  }

  @override
  Future<bool> showNoAdsRewardedAd() async {
    if (kIsWeb || AdService.instance.isAdFreeActive || _showingRewarded || _showingFullscreenAd || _showingAppOpen) return false;
    _showingRewarded = true;
    try {
      await initialize();
      if (_noAdsRewarded == null) await _loadNoAdsRewarded();
      final ad = _noAdsRewarded;
      if (ad == null) { debugPrint('[YandexAds] No-ads rewarded unavailable; no entitlement granted'); return false; }
      _noAdsRewarded = null;
      _showingFullscreenAd = true;
      final dismissed = Completer<void>();
      var opened = false;
      var rewardEarned = false;
      void finish() {
        if (opened) { opened = false; AdService.instance.notifyAdClosed(); }
        if (!dismissed.isCompleted) dismissed.complete();
      }
      ad.setAdEventListener(eventListener: RewardedAdEventListener(
        onAdShown: () { opened = true; AdService.instance.notifyAdOpened(); },
        onAdFailedToShow: (error) { debugPrint('[YandexAds] No-ads rewarded show failed: ${error.description}'); finish(); },
        onAdDismissed: finish,
        onAdClicked: () => debugPrint('[YandexAds] No-ads rewarded clicked'),
        onAdImpression: (_) => debugPrint('[YandexAds] No-ads rewarded impression'),
        onRewarded: (reward) { rewardEarned = true; debugPrint('[YandexAds] No-ads reward earned: ${reward.amount} ${reward.type}'); },
      ));
      try { await ad.show(); await dismissed.future.timeout(_showTimeout); return rewardEarned; }
      finally { finish(); ad.destroy(); _showingFullscreenAd = false; unawaited(_loadNoAdsRewarded()); }
    } catch (error, stackTrace) {
      debugPrint('[YandexAds] No-ads rewarded flow failed: $error\\n$stackTrace');
      return false;
    } finally { _showingRewarded = false; }
  }
  @override
  void dispose() {
    _bannerRetryTimer?.cancel();
    _bannerLoadTimeoutTimer?.cancel();
    _interstitialRetryTimer?.cancel();
    _rewardedRetryTimer?.cancel();
    _noAdsRewardedRetryTimer?.cancel();
    _appOpenRetryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _bannerStateSubscription?.cancel();
    _bannerEventSubscription?.cancel();
    _bannerEventSubscription = null;
    _banner?.destroy();
    _banner = null;
    _visibleBanner.value = null;
    _visibleBanner.dispose();
    _interstitial?.destroy();
    _interstitial = null;
    _rewarded?.destroy();
    _rewarded = null;
    _noAdsRewarded?.destroy();
    _noAdsRewarded = null;
    _appOpenAd?.destroy();
    _appOpenAd = null;
  }
}
