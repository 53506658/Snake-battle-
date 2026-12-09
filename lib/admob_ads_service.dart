import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_service.dart';
import 'yandex_app_open_fallback.dart';

/// Google Mobile Ads service. Yandex demand, when enabled in AdMob, is served
/// through Google's mediation adapter; the app itself always requests the
/// configured AdMob ad units.
class AdMobAdService extends BaseAdService with WidgetsBindingObserver {
  AdMobAdService();

  static const String appId = 'ca-app-pub-1727125738804934~8565035006';
  static const String bannerAdUnitId = 'ca-app-pub-1727125738804934/1437801137';
  static const String nativeAdUnitId = 'ca-app-pub-1727125738804934/1549481772';
  static const String interstitialAdUnitId =
      'ca-app-pub-1727125738804934/9863086065';
  static const String rewardedAdUnitId =
      'ca-app-pub-1727125738804934/7232606183';
  static const String noAdsRewardedAdUnitId =
      'ca-app-pub-1727125738804934/8873969225';
  static const String appOpenAdUnitId =
      'ca-app-pub-1727125738804934/8884599206';

  static const Duration _retryDelay = Duration(seconds: 30);
  static const Duration _rewardedLoadTimeout = Duration(seconds: 15);
  static const Duration _appOpenCacheDuration = Duration(hours: 4);

  Future<void>? _initialization;
  final ValueNotifier<BannerAd?> _bannerAd = ValueNotifier(null);
  final YandexAdService _yandexFallback = YandexAdService();
  bool _usingYandexBanner = false;
  final ValueNotifier<int> _bannerFallbackVersion = ValueNotifier<int>(0);
  bool _yandexFallbackInitialized = false;
  bool _isLoadingBanner = false;
  bool _isLoadingInterstitial = false;
  bool _isLoadingRewarded = false;
  bool _isLoadingNoAdsRewarded = false;
  bool _isShowingRewarded = false;
  bool _isShowingAppOpen = false;
  bool _isShowingFullscreenAd = false;
  bool _isLoadingAppOpen = false;
  bool _appIsForeground = false;
  bool _gameplayActive = false;
  bool _shouldShowAppOpenWhenLoaded = false;
  AppOpenAd? _appOpenAd;
  DateTime? _appOpenLoadedAt;
  Timer? _appOpenRetryTimer;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;
  RewardedAd? _noAdsRewardedAd;
  Completer<void>? _noAdsRewardedLoadCompleter;
  Timer? _bannerRetryTimer;
  Timer? _interstitialRetryTimer;
  Timer? _rewardedRetryTimer;
  Completer<void>? _rewardedLoadCompleter;

  @override
  Future<void> initialize() {
    if (kIsWeb) return Future<void>.value();
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      final status = await MobileAds.instance.initialize();
      for (final entry in status.adapterStatuses.entries) {
        debugPrint(
          'AdMob adapter ${entry.key}: ${entry.value.state} '
          '(${entry.value.description})',
        );
      }
      WidgetsBinding.instance.addObserver(this);
      _appIsForeground =
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      _shouldShowAppOpenWhenLoaded = _appIsForeground;

      // Preload full-screen formats before the player needs them.
      _loadAppOpenAd();
      _loadInterstitialAd();
      _loadRewardedAd();
      _loadNoAdsRewardedAd();
    } catch (error, stackTrace) {
      _initialization = null;
      debugPrint(
        'Google Mobile Ads initialization failed: $error\n$stackTrace',
      );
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
    if (state == AppLifecycleState.resumed) {
      _appIsForeground = true;
      if (_gameplayActive || AdService.instance.isAdFreeActive || _isShowingAppOpen || _isShowingFullscreenAd) return;
      if (_appOpenAd != null) {
        _shouldShowAppOpenWhenLoaded = false;
        _showAppOpenAd();
      } else {
        _shouldShowAppOpenWhenLoaded = true;
        _loadAppOpenAd();
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _appIsForeground = false;
    }
  }

  void _loadAppOpenAd() {
    if (kIsWeb ||
        _isLoadingAppOpen ||
        _appOpenAd != null ||
        _isShowingAppOpen) {
      return;
    }
    _isLoadingAppOpen = true;
    unawaited(
      AppOpenAd.load(
        adUnitId: appOpenAdUnitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _isLoadingAppOpen = false;
            _appOpenRetryTimer?.cancel();
            _appOpenAd = ad;
            _appOpenLoadedAt = DateTime.now();
            debugPrint('AdMob app-open ad loaded successfully.');
            if (_appIsForeground && !_gameplayActive && _shouldShowAppOpenWhenLoaded) {
              _shouldShowAppOpenWhenLoaded = false;
              _showAppOpenAd();
            }
          },
          onAdFailedToLoad: (error) {
            _isLoadingAppOpen = false;
            debugPrint('AdMob app-open ad failed to load: $error');
            if (_appIsForeground && !_gameplayActive && _shouldShowAppOpenWhenLoaded) {
              _shouldShowAppOpenWhenLoaded = false;
              unawaited(YandexAppOpenFallback.loadAndShow());
            }
            _scheduleAppOpenRetry();
          },
        ),
      ).catchError((Object error, StackTrace stackTrace) {
        _isLoadingAppOpen = false;
        debugPrint('AdMob app-open request failed: $error\n$stackTrace');
        if (_appIsForeground && _shouldShowAppOpenWhenLoaded) {
          _shouldShowAppOpenWhenLoaded = false;
          unawaited(YandexAppOpenFallback.loadAndShow());
        }
        _scheduleAppOpenRetry();
      }),
    );
  }

  void _scheduleAppOpenRetry() {
    if (_appOpenRetryTimer?.isActive == true) return;
    _appOpenRetryTimer = Timer(_retryDelay, _loadAppOpenAd);
  }

  void _showAppOpenAd() {
    if (_gameplayActive || AdService.instance.isAdFreeActive || _isShowingAppOpen || _isShowingFullscreenAd || !_appIsForeground) {
      return;
    }
    final ad = _appOpenAd;
    if (ad == null) {
      _loadAppOpenAd();
      return;
    }
    final loadedAt = _appOpenLoadedAt;
    if (loadedAt == null ||
        DateTime.now().difference(loadedAt) > _appOpenCacheDuration) {
      _appOpenAd = null;
      _appOpenLoadedAt = null;
      unawaited(ad.dispose());
      _loadAppOpenAd();
      return;
    }

    _appOpenAd = null;
    _appOpenLoadedAt = null;
    _isShowingAppOpen = true;
    _isShowingFullscreenAd = true;
    var wasShown = false;

    void finish() {
      if (!_isShowingAppOpen) return;
      _isShowingAppOpen = false;
      _isShowingFullscreenAd = false;
      if (wasShown) AdService.instance.notifyAdClosed();
      unawaited(ad.dispose());
      _loadAppOpenAd();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
      onAdShowedFullScreenContent: (_) {
        wasShown = true;
        AdService.instance.notifyAdOpened();
      },
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('AdMob app-open ad failed to show: $error');
        finish();
        if (!_gameplayActive) unawaited(YandexAppOpenFallback.loadAndShow());
      },
    );

    unawaited(
      ad.show().catchError((Object error, StackTrace stackTrace) {
        debugPrint('AdMob app-open show failed: $error\n$stackTrace');
        finish();
      }),
    );
  }

  @override
  void showBannerAd(BuildContext context) {
    if (kIsWeb || _isLoadingBanner || _bannerAd.value != null) return;
    unawaited(_loadBannerAd(context));
  }

  Future<void> _loadBannerAd(BuildContext context) async {
    if (_isLoadingBanner || _bannerAd.value != null || !context.mounted) return;
    _isLoadingBanner = true;
    try {
      await initialize();
      if (!context.mounted) {
        _isLoadingBanner = false;
        return;
      }

      final ad = BannerAd(
        adUnitId: bannerAdUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (loadedAd) {
            _isLoadingBanner = false;
            _bannerRetryTimer?.cancel();
            _bannerAd.value = loadedAd as BannerAd;
            debugPrint('AdMob banner loaded successfully.');
          },
          onAdFailedToLoad: (failedAd, error) {
            _isLoadingBanner = false;
            debugPrint('AdMob banner failed to load: $error; switching to Yandex fallback.');
            unawaited(failedAd.dispose());
            _activateYandexBannerFallback(context);
          },
        ),
      );
      await ad.load();
    } catch (error, stackTrace) {
      _isLoadingBanner = false;
      debugPrint('AdMob banner request failed: $error\\n$stackTrace; switching to Yandex fallback.');
      _activateYandexBannerFallback(context);
    }
  }

  void _activateYandexBannerFallback(BuildContext context) {
    if (!context.mounted) return;
    if (!_usingYandexBanner) {
      _usingYandexBanner = true;
      _bannerFallbackVersion.value++;
    }
    unawaited(() async {
      try {
        await _ensureYandexFallbackInitialized();
        if (context.mounted) _yandexFallback.showBannerAd(context);
      } catch (error, stackTrace) {
        debugPrint('[AdMob->Yandex] Banner fallback failed: $error\\n$stackTrace');
      }
    }());
  }

  Future<void> _ensureYandexFallbackInitialized() async {
    if (_yandexFallbackInitialized) return;
    await _yandexFallback.initialize();
    _yandexFallbackInitialized = true;
    debugPrint('[AdMob->Yandex] Fallback SDK initialized.');
  }

  void _scheduleBannerRetry(BuildContext context) {
    if (!context.mounted || _bannerRetryTimer?.isActive == true) return;
    _bannerRetryTimer = Timer(_retryDelay, () {
      if (context.mounted && _bannerAd.value == null) {
        unawaited(_loadBannerAd(context));
      }
    });
  }

  @override
  Widget buildBannerAd(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: _bannerFallbackVersion,
      builder: (context, version, child) {
        if (_usingYandexBanner) return _yandexFallback.buildBannerAd(context);
        return ValueListenableBuilder<BannerAd?>(
      valueListenable: _bannerAd,
      builder: (context, ad, child) {
        if (ad == null) return const SizedBox.shrink();
        return SizedBox(
          width: double.infinity,
          height: ad.size.height.toDouble(),
          child: Center(
            child: SizedBox(
              width: ad.size.width.toDouble(),
              height: ad.size.height.toDouble(),
              child: AdWidget(ad: ad),
            ),
          ),
        );
        },
        );
      },
    );
  }

  @override
  Future<void> showInterstitialAd() async {
    if (kIsWeb || AdService.instance.isAdFreeActive) return;
    await _requestInterstitialAd();
  }

  Future<void> _requestInterstitialAd() async {
    if (AdService.instance.isAdFreeActive || _isShowingAppOpen || _isShowingFullscreenAd) return;
    try {
      await initialize();
    } catch (error, stackTrace) {
      debugPrint('Interstitial initialization failed: $error\n$stackTrace');
      return;
    }

    final ad = _interstitialAd;
    if (ad == null) {
      // Never show an interstitial unexpectedly after the game-over dialog
      // has already been dismissed. Preload it for the next natural break.
      _loadInterstitialAd();
      debugPrint('Interstitial skipped: no loaded ad was ready.');
      return;
    }

    _interstitialAd = null;
    await _presentInterstitialAd(ad);
  }

  void _loadInterstitialAd() {
    if (kIsWeb || _isLoadingInterstitial || _interstitialAd != null) return;
    _isLoadingInterstitial = true;
    unawaited(
      InterstitialAd.load(
        adUnitId: interstitialAdUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _isLoadingInterstitial = false;
            _interstitialRetryTimer?.cancel();
            _interstitialAd = ad;
            debugPrint('AdMob interstitial loaded successfully.');
          },
          onAdFailedToLoad: (error) {
            _isLoadingInterstitial = false;
            debugPrint('AdMob interstitial failed to load: $error');
            _scheduleInterstitialRetry();
          },
        ),
      ).catchError((Object error, StackTrace stackTrace) {
        _isLoadingInterstitial = false;
        debugPrint('AdMob interstitial request failed: $error\n$stackTrace');
        _scheduleInterstitialRetry();
      }),
    );
  }

  void _scheduleInterstitialRetry() {
    if (_interstitialRetryTimer?.isActive == true) return;
    _interstitialRetryTimer = Timer(_retryDelay, _loadInterstitialAd);
  }

  Future<void> _presentInterstitialAd(InterstitialAd ad) async {
    _isShowingFullscreenAd = true;
    final dismissed = Completer<void>();
    var disposed = false;
    var wasShown = false;
    void finish() {
      if (disposed) return;
      disposed = true;
      _isShowingFullscreenAd = false;
      if (wasShown) {
        wasShown = false;
        AdService.instance.notifyAdClosed();
      }
      unawaited(ad.dispose());
      _loadInterstitialAd();
      if (!dismissed.isCompleted) dismissed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (_) {
        wasShown = true;
        AdService.instance.notifyAdOpened();
      },
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('AdMob interstitial failed to show: $error');
        finish();
      },
    );

    try {
      await ad.show();
      // Keep gameplay paused until the full-screen ad is actually dismissed.
      await dismissed.future.timeout(const Duration(minutes: 2));
    } on TimeoutException {
      debugPrint('AdMob interstitial dismissal timed out; releasing gameplay.');
      finish();
    } catch (error, stackTrace) {
      debugPrint('AdMob interstitial show failed: $error\\n$stackTrace');
      finish();
    }
  }

  @override
  Future<bool> showRewardedAd() async {
    if (kIsWeb || _isShowingRewarded || _isShowingAppOpen ||
        _isShowingFullscreenAd) {
      return false;
    }
    try {
      await initialize();
    } catch (error, stackTrace) {
      debugPrint('Rewarded initialization failed: $error\\n$stackTrace; using Yandex fallback.');
      return _showYandexRewardedFallback();
    }

    final ad = await _getRewardedAd();
    if (ad == null) {
      debugPrint('Rewarded ad unavailable after preload wait; using Yandex fallback.');
      return _showYandexRewardedFallback();
    }

    _rewardedAd = null;
    _isShowingRewarded = true;
    _isShowingFullscreenAd = true;
    final result = Completer<bool>();
    var rewardGranted = false;
    var finished = false;
    var wasShown = false;
    var failedToPresent = false;

    void finish(bool value) {
      if (finished) return;
      finished = true;
      _isShowingRewarded = false;
      _isShowingFullscreenAd = false;
      if (wasShown) {
        wasShown = false;
        AdService.instance.notifyAdClosed();
      }
      unawaited(ad.dispose());
      if (!result.isCompleted) result.complete(value);
      _loadRewardedAd();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (_) {
        wasShown = true;
        AdService.instance.notifyAdOpened();
      },
      onAdDismissedFullScreenContent: (_) => finish(rewardGranted),
      onAdFailedToShowFullScreenContent: (_, error) {
        failedToPresent = true;
        debugPrint('AdMob rewarded ad failed to show: $error; trying Yandex fallback.');
        finish(false);
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (_, reward) {
          rewardGranted = true;
          debugPrint('AdMob reward earned: ${reward.amount} ${reward.type}');
        },
      );
    } catch (error, stackTrace) {
      failedToPresent = true;
      debugPrint('AdMob rewarded show failed: $error\\n$stackTrace; trying Yandex fallback.');
      finish(false);
    }

    final earned = await result.future;
    if (!earned && failedToPresent) return _showYandexRewardedFallback();
    return earned;
  }


  Future<bool> _showYandexRewardedFallback() async {
    try {
      await _ensureYandexFallbackInitialized();
      debugPrint('[AdMob->Yandex] Showing Yandex rewarded fallback.');
      return await _yandexFallback.showRewardedAd();
    } catch (error, stackTrace) {
      debugPrint('[AdMob->Yandex] Rewarded fallback failed: $error\\n$stackTrace');
      return false;
    }
  }

  @override
  Future<void> waitForAppOpenToFinish() async {
    // On cold start AdMob may load and display App Open asynchronously.
    // Do not put the optional rewarded offer on top of that fullscreen ad.
    final deadline = DateTime.now().add(const Duration(seconds: 30));
    while ((_isShowingAppOpen || _shouldShowAppOpenWhenLoaded || _isLoadingAppOpen) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!_isShowingAppOpen && DateTime.now().isAfter(deadline)) {
      // If the app-open request did not settle in time, skip this cold-start
      // impression rather than allowing it to appear over the reward offer.
      _shouldShowAppOpenWhenLoaded = false;
    }
    while (_isShowingAppOpen) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  @override
  Future<bool> showNoAdsRewardedAd() async {
    if (kIsWeb || AdService.instance.isAdFreeActive || _isShowingRewarded || _isShowingAppOpen || _isShowingFullscreenAd) return false;
    try { await initialize(); } catch (error, stackTrace) { debugPrint('No-ads rewarded initialization failed: $error\\n$stackTrace; using Yandex fallback.'); try { await _ensureYandexFallbackInitialized(); return await _yandexFallback.showNoAdsRewardedAd(); } catch (fallbackError, fallbackStack) { debugPrint('[AdMob->Yandex] No-ads rewarded initialization fallback failed: $fallbackError\\n$fallbackStack'); return false; } }
    final ad = await _getNoAdsRewardedAd();
    if (ad == null) {
      debugPrint('No-ads rewarded ad unavailable; using Yandex fallback.');
      try {
        await _ensureYandexFallbackInitialized();
        return await _yandexFallback.showNoAdsRewardedAd();
      } catch (error, stackTrace) {
        debugPrint('[AdMob->Yandex] No-ads rewarded fallback failed: $error\\n$stackTrace');
        return false;
      }
    }
    _noAdsRewardedAd = null;
    _isShowingRewarded = true;
    _isShowingFullscreenAd = true;
    final result = Completer<bool>();
    var rewardGranted = false;
    var finished = false;
    var wasShown = false;
    var failedToPresent = false;
    void finish(bool value) {
      if (finished) return;
      finished = true;
      _isShowingRewarded = false;
      _isShowingFullscreenAd = false;
      if (wasShown) {
        wasShown = false;
        AdService.instance.notifyAdClosed();
      }
      unawaited(ad.dispose());
      if (!result.isCompleted) result.complete(value);
      _loadNoAdsRewardedAd();
    }
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (_) {
        wasShown = true;
        AdService.instance.notifyAdOpened();
      },
      onAdDismissedFullScreenContent: (_) => finish(rewardGranted),
      onAdFailedToShowFullScreenContent: (_, error) { failedToPresent = true; debugPrint('No-ads rewarded ad failed to show: $error; trying Yandex fallback.'); finish(false); },
    );
    try {
      await ad.show(onUserEarnedReward: (_, reward) { rewardGranted = true; debugPrint('AdMob no-ads reward earned: ${reward.amount} ${reward.type}'); });
    } catch (error, stackTrace) { failedToPresent = true; debugPrint('No-ads rewarded show failed: $error\\n$stackTrace; trying Yandex fallback.'); finish(false); }
    final earned = await result.future;
    if (!earned && failedToPresent) {
      try { await _ensureYandexFallbackInitialized(); return await _yandexFallback.showNoAdsRewardedAd(); } catch (fallbackError, fallbackStack) { debugPrint('[AdMob->Yandex] No-ads rewarded presentation fallback failed: $fallbackError\\n$fallbackStack'); }
    }
    return earned;
  }

  Future<RewardedAd?> _getNoAdsRewardedAd() async {
    if (_noAdsRewardedAd != null) return _noAdsRewardedAd;
    _loadNoAdsRewardedAd();
    final completer = _noAdsRewardedLoadCompleter;
    if (completer == null) return _noAdsRewardedAd;
    try { await completer.future.timeout(_rewardedLoadTimeout); } on TimeoutException { debugPrint('No-ads rewarded load timed out.'); }
    return _noAdsRewardedAd;
  }

  void _loadNoAdsRewardedAd() {
    if (kIsWeb || _isLoadingNoAdsRewarded || _noAdsRewardedAd != null) return;
    _isLoadingNoAdsRewarded = true;
    final completer = Completer<void>();
    _noAdsRewardedLoadCompleter = completer;
    unawaited(RewardedAd.load(
      adUnitId: noAdsRewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) { _isLoadingNoAdsRewarded = false; _noAdsRewardedAd = ad; debugPrint('AdMob no-ads rewarded ad loaded successfully.'); if (!completer.isCompleted) completer.complete(); },
        onAdFailedToLoad: (error) { _isLoadingNoAdsRewarded = false; debugPrint('AdMob no-ads rewarded ad failed to load: $error'); if (!completer.isCompleted) completer.complete(); },
      ),
    ).catchError((Object error, StackTrace stackTrace) { _isLoadingNoAdsRewarded = false; debugPrint('AdMob no-ads rewarded request failed: $error\\n$stackTrace'); if (!completer.isCompleted) completer.complete(); }));
  }
  Future<RewardedAd?> _getRewardedAd() async {
    if (_rewardedAd != null) return _rewardedAd;
    _loadRewardedAd();
    final completer = _rewardedLoadCompleter;
    if (completer == null) return _rewardedAd;
    try {
      await completer.future.timeout(_rewardedLoadTimeout);
    } on TimeoutException {
      debugPrint('Rewarded ad load timed out after $_rewardedLoadTimeout.');
    }
    return _rewardedAd;
  }

  void _loadRewardedAd() {
    if (kIsWeb || _isLoadingRewarded || _rewardedAd != null) return;
    _isLoadingRewarded = true;
    final completer = Completer<void>();
    _rewardedLoadCompleter = completer;

    unawaited(
      RewardedAd.load(
        adUnitId: rewardedAdUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            _isLoadingRewarded = false;
            _rewardedRetryTimer?.cancel();
            _rewardedAd = ad;
            debugPrint('AdMob rewarded ad loaded successfully.');
            if (!completer.isCompleted) completer.complete();
          },
          onAdFailedToLoad: (error) {
            _isLoadingRewarded = false;
            debugPrint('AdMob rewarded ad failed to load: $error');
            if (!completer.isCompleted) completer.complete();
            _scheduleRewardedRetry();
          },
        ),
      ).catchError((Object error, StackTrace stackTrace) {
        _isLoadingRewarded = false;
        debugPrint('AdMob rewarded request failed: $error\n$stackTrace');
        if (!completer.isCompleted) completer.complete();
        _scheduleRewardedRetry();
      }),
    );
  }

  void _scheduleRewardedRetry() {
    if (_rewardedRetryTimer?.isActive == true) return;
    _rewardedRetryTimer = Timer(_retryDelay, _loadRewardedAd);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _appOpenRetryTimer?.cancel();
    _bannerRetryTimer?.cancel();
    _interstitialRetryTimer?.cancel();
    _rewardedRetryTimer?.cancel();
    final banner = _bannerAd.value;
    _bannerAd.value = null;
    _bannerAd.dispose();
    _bannerFallbackVersion.dispose();
    _yandexFallback.dispose();
    if (banner != null) unawaited(banner.dispose());
    final interstitial = _interstitialAd;
    _interstitialAd = null;
    if (interstitial != null) unawaited(interstitial.dispose());
    final rewarded = _rewardedAd;
    _rewardedAd = null;
    if (rewarded != null) unawaited(rewarded.dispose());
    final noAdsRewarded = _noAdsRewardedAd;
    _noAdsRewardedAd = null;
    if (noAdsRewarded != null) unawaited(noAdsRewarded.dispose());
    final appOpen = _appOpenAd;
    _appOpenAd = null;
    if (appOpen != null) unawaited(appOpen.dispose());
  }
}