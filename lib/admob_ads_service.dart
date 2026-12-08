import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_service.dart';

/// Google Mobile Ads service. Yandex demand, when enabled in AdMob, is served
/// through Google's mediation adapter; the app itself always requests the
/// configured AdMob ad units.
class AdMobAdService extends BaseAdService {
  static final AdMobAdService _instance = AdMobAdService._internal();

  factory AdMobAdService() => _instance;

  AdMobAdService._internal();

  static const String appId = 'ca-app-pub-1727125738804934~8565035006';
  static const String bannerAdUnitId = 'ca-app-pub-1727125738804934/1437801137';
  static const String nativeAdUnitId = 'ca-app-pub-1727125738804934/1549481772';
  static const String interstitialAdUnitId =
      'ca-app-pub-1727125738804934/9863086065';
  static const String rewardedAdUnitId =
      'ca-app-pub-1727125738804934/7232606183';
  static const String appOpenAdUnitId =
      'ca-app-pub-1727125738804934/8884599206';

  static const Duration _retryDelay = Duration(seconds: 30);
  static const Duration _rewardedLoadTimeout = Duration(seconds: 15);

  Future<void>? _initialization;
  final ValueNotifier<BannerAd?> _bannerAd = ValueNotifier(null);
  bool _isLoadingBanner = false;
  bool _isLoadingInterstitial = false;
  bool _isLoadingRewarded = false;
  bool _isShowingRewarded = false;
  InterstitialAd? _interstitialAd;
  RewardedAd? _rewardedAd;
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
      // Preload full-screen formats before the player needs them.
      _loadInterstitialAd();
      _loadRewardedAd();
    } catch (error, stackTrace) {
      _initialization = null;
      debugPrint(
        'Google Mobile Ads initialization failed: $error\n$stackTrace',
      );
      rethrow;
    }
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
            debugPrint('AdMob banner failed to load: $error');
            unawaited(failedAd.dispose());
            _scheduleBannerRetry(context);
          },
        ),
      );
      await ad.load();
    } catch (error, stackTrace) {
      _isLoadingBanner = false;
      debugPrint('AdMob banner request failed: $error\n$stackTrace');
      _scheduleBannerRetry(context);
    }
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
  }

  @override
  void showInterstitialAd() {
    if (kIsWeb) return;
    unawaited(_requestInterstitialAd());
  }

  Future<void> _requestInterstitialAd() async {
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
    var disposed = false;
    void finish() {
      if (disposed) return;
      disposed = true;
      unawaited(ad.dispose());
      _loadInterstitialAd();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (_) => AdService.instance.notifyAdOpened(),
      onAdDismissedFullScreenContent: (_) {
        AdService.instance.notifyAdClosed();
        finish();
      },
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('AdMob interstitial failed to show: $error');
        AdService.instance.notifyAdClosed();
        finish();
      },
    );

    try {
      await ad.show();
    } catch (error, stackTrace) {
      debugPrint('AdMob interstitial show failed: $error\n$stackTrace');
      AdService.instance.notifyAdClosed();
      finish();
    }
  }

  @override
  Future<bool> showRewardedAd() async {
    if (kIsWeb || _isShowingRewarded) return false;
    try {
      await initialize();
    } catch (error, stackTrace) {
      debugPrint('Rewarded initialization failed: $error\n$stackTrace');
      return false;
    }

    final ad = await _getRewardedAd();
    if (ad == null) {
      debugPrint('Rewarded ad unavailable after preload wait.');
      return false;
    }

    _rewardedAd = null;
    _isShowingRewarded = true;
    final result = Completer<bool>();
    var rewardGranted = false;
    var finished = false;

    void finish(bool value) {
      if (finished) return;
      finished = true;
      _isShowingRewarded = false;
      unawaited(ad.dispose());
      AdService.instance.notifyAdClosed();
      if (!result.isCompleted) result.complete(value);
      _loadRewardedAd();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (_) => AdService.instance.notifyAdOpened(),
      onAdDismissedFullScreenContent: (_) => finish(rewardGranted),
      onAdFailedToShowFullScreenContent: (_, error) {
        debugPrint('AdMob rewarded ad failed to show: $error');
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
      debugPrint('AdMob rewarded show failed: $error\n$stackTrace');
      finish(false);
    }

    return result.future;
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
    _bannerRetryTimer?.cancel();
    _interstitialRetryTimer?.cancel();
    _rewardedRetryTimer?.cancel();
    final banner = _bannerAd.value;
    _bannerAd.value = null;
    _bannerAd.dispose();
    if (banner != null) unawaited(banner.dispose());
    final interstitial = _interstitialAd;
    _interstitialAd = null;
    if (interstitial != null) unawaited(interstitial.dispose());
    final rewarded = _rewardedAd;
    _rewardedAd = null;
    if (rewarded != null) unawaited(rewarded.dispose());
  }
}