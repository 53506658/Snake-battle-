import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_service.dart';
import 'yandex_ads_service.dart';

/// Google Mobile Ads service. Yandex demand, when enabled in AdMob, is served
/// through Google's mediation adapter; the app itself always requests the
/// configured AdMob ad units.
class AdMobAdService extends BaseAdService with WidgetsBindingObserver {
  AdMobAdService();

  static const String appId = 'ca-app-pub-1727125738804934~8565035006';
  static const String bannerAdUnitId = 'ca-app-pub-1727125738804934/1437801137';
  static const String rewardedAdUnitId =
      'ca-app-pub-1727125738804934/7232606183';
  static const String noAdsRewardedAdUnitId =
      'ca-app-pub-1727125738804934/8873969225';
  static const String appOpenAdUnitId =
      'ca-app-pub-1727125738804934/8884599206';

  static const Duration _retryDelay = Duration(seconds: 30);
  static const Duration _bannerLoadTimeout = Duration(seconds: 15);
  static const Duration _rewardedLoadTimeout = Duration(seconds: 15);
  static const Duration _appOpenCacheDuration = Duration(hours: 4);
  static const Duration _appOpenStartupDeadline = Duration(seconds: 5);
  static const Duration _minimumBackgroundDuration = Duration(minutes: 2);
  static const Duration _minimumAppOpenInterval = Duration(minutes: 4);

  Future<void>? _initialization;
  final ValueNotifier<BannerAd?> _bannerAd = ValueNotifier(null);
  final YandexAdService _yandexFallback = YandexAdService();
  bool _usingYandexBanner = false;
  final ValueNotifier<int> _bannerFallbackVersion = ValueNotifier<int>(0);
  bool _yandexFallbackInitialized = false;
  bool _isLoadingBanner = false;
  bool _isLoadingRewarded = false;
  bool _isLoadingNoAdsRewarded = false;
  bool _isShowingRewarded = false;
  bool _isShowingAppOpen = false;
  bool _isShowingFullscreenAd = false;
  bool _isLoadingAppOpen = false;
  bool _appIsForeground = false;
  bool _gameplayActive = false;
  DateTime? _backgroundedAt;
  DateTime? _lastAppOpenShownAt;
  bool _shouldShowAppOpenWhenLoaded = false;
  AppOpenAd? _appOpenAd;
  DateTime? _appOpenLoadedAt;
  Timer? _appOpenRetryTimer;
  Timer? _appOpenDeadlineTimer;
  RewardedAd? _rewardedAd;
  RewardedAd? _noAdsRewardedAd;
  Completer<void>? _noAdsRewardedLoadCompleter;
  Timer? _bannerRetryTimer;
  Timer? _bannerLoadTimeoutTimer;
  BannerAd? _pendingBannerAd;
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
      _shouldShowAppOpenWhenLoaded = _appIsForeground && !_gameplayActive;
      if (_shouldShowAppOpenWhenLoaded) {
        _appOpenDeadlineTimer?.cancel();
        _appOpenDeadlineTimer = Timer(_appOpenStartupDeadline, () {
          _shouldShowAppOpenWhenLoaded = false;
          debugPrint('[AdMob] App-open skipped: startup load deadline expired.');
        });
      }
      _loadAppOpenAd();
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
    _yandexFallback.setGameplayActive(active);
    if (active) _shouldShowAppOpenWhenLoaded = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appIsForeground = true;
      final backgroundedAt = _backgroundedAt;
      _backgroundedAt = null;
      final now = DateTime.now();
      final awayLongEnough = backgroundedAt != null &&
          now.difference(backgroundedAt) >= _minimumBackgroundDuration;
      final cooldownPassed = _lastAppOpenShownAt == null ||
          now.difference(_lastAppOpenShownAt!) >= _minimumAppOpenInterval;
      if (!awayLongEnough || !cooldownPassed) {
        _shouldShowAppOpenWhenLoaded = false;
        return;
      }
      if (_gameplayActive || AdService.instance.isAdFreeActive ||
          _isShowingAppOpen || _isShowingFullscreenAd) return;
      if (_appOpenAd != null) {
        _shouldShowAppOpenWhenLoaded = false;
        _showAppOpenAd();
      } else {
        // Never wait for a late App Open request or show it unexpectedly.
        // Preload only for a later eligible foreground transition.
        _shouldShowAppOpenWhenLoaded = false;
        _loadAppOpenAd();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _appIsForeground = false;
      _backgroundedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.inactive) {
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
            // Only show for the same eligible foreground event. A load that
            // completes after gameplay begins or after the deadline is cached
            // for a future eligible return; it must never interrupt a game.
            if (_appIsForeground &&
                !_gameplayActive &&
                !AdService.instance.isAdFreeActive &&
                _shouldShowAppOpenWhenLoaded) {
              _shouldShowAppOpenWhenLoaded = false;
              _appOpenDeadlineTimer?.cancel();
              _showAppOpenAd();
            }
          },
          onAdFailedToLoad: (error) {
            _isLoadingAppOpen = false;
            debugPrint('AdMob app-open ad failed to load: $error');
            if (_appIsForeground && !_gameplayActive) {
              _shouldShowAppOpenWhenLoaded = false;
            }
            _scheduleAppOpenRetry();
          },
        ),
      ).catchError((Object error, StackTrace stackTrace) {
        _isLoadingAppOpen = false;
        debugPrint('AdMob app-open request failed: $error\\n$stackTrace');
        if (_appIsForeground && !_gameplayActive) {
          _shouldShowAppOpenWhenLoaded = false;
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
    if (_gameplayActive ||
        AdService.instance.isAdFreeActive ||
        _isShowingAppOpen ||
        _isShowingFullscreenAd ||
        !_appIsForeground) {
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
        _lastAppOpenShownAt = DateTime.now();
        AdService.instance.notifyAdOpened();
      },
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('AdMob app-open ad failed to show: $error');
        finish();
      },
    );

    unawaited(
      ad.show().catchError((Object error, StackTrace stackTrace) {
        debugPrint('AdMob app-open show failed: $error\\n$stackTrace');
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
        size: AdSize(
          width: MediaQuery.sizeOf(context).width.truncate(),
          height: 40,
        ),
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (loadedAd) {
            if (!identical(_pendingBannerAd, loadedAd) || _usingYandexBanner) {
              unawaited(loadedAd.dispose());
              return;
            }
            _bannerLoadTimeoutTimer?.cancel();
            _pendingBannerAd = null;
            _isLoadingBanner = false;
            _bannerRetryTimer?.cancel();
            _bannerAd.value = loadedAd as BannerAd;
            debugPrint('AdMob banner loaded successfully.');
          },
          onAdFailedToLoad: (failedAd, error) {
            if (!identical(_pendingBannerAd, failedAd)) {
              unawaited(failedAd.dispose());
              return;
            }
            _bannerLoadTimeoutTimer?.cancel();
            _pendingBannerAd = null;
            _isLoadingBanner = false;
            debugPrint('AdMob banner failed to load: $error; switching to Yandex fallback.');
            unawaited(failedAd.dispose());
            _activateYandexBannerFallback(context);
          },
        ),
      );
      _pendingBannerAd = ad;
      _bannerLoadTimeoutTimer?.cancel();
      _bannerLoadTimeoutTimer = Timer(_bannerLoadTimeout, () {
        if (!identical(_pendingBannerAd, ad)) return;
        _pendingBannerAd = null;
        _isLoadingBanner = false;
        debugPrint('AdMob banner timed out after $_bannerLoadTimeout; switching to Yandex fallback.');
        unawaited(ad.dispose());
        _activateYandexBannerFallback(context);
      });
      await ad.load();
    } catch (error, stackTrace) {
      _bannerLoadTimeoutTimer?.cancel();
      final pending = _pendingBannerAd;
      _pendingBannerAd = null;
      _isLoadingBanner = false;
      if (pending != null) unawaited(pending.dispose());
      debugPrint('AdMob banner request failed: $error\\n$stackTrace; switching to Yandex fallback.');
      _activateYandexBannerFallback(context);
    }
  }

  void _activateYandexBannerFallback(BuildContext context) {
    _bannerLoadTimeoutTimer?.cancel();
    _isLoadingBanner = false;
    final pending = _pendingBannerAd;
    _pendingBannerAd = null;
    if (pending != null) unawaited(pending.dispose());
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
    final deadline = DateTime.now().add(_appOpenStartupDeadline);
    while ((_isShowingAppOpen || _shouldShowAppOpenWhenLoaded) &&
        DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (_shouldShowAppOpenWhenLoaded && !_isShowingAppOpen) {
      _shouldShowAppOpenWhenLoaded = false;
      debugPrint('[AdMob] App-open skipped: load exceeded startup deadline.');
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
    _appOpenDeadlineTimer?.cancel();
    _bannerRetryTimer?.cancel();
    _bannerLoadTimeoutTimer?.cancel();
    _rewardedRetryTimer?.cancel();
    final banner = _bannerAd.value;
    final pendingBanner = _pendingBannerAd;
    _pendingBannerAd = null;
    _bannerAd.value = null;
    _bannerAd.dispose();
    _bannerFallbackVersion.dispose();
    _yandexFallback.dispose();
    if (banner != null) unawaited(banner.dispose());
    if (pendingBanner != null) unawaited(pendingBanner.dispose());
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