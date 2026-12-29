import 'package:material_ui/material_ui.dart';

import 'crazygames_ads.dart' as crazygames;

typedef AdAudioCallback = void Function();

class AdService {
  AdService._();
  static final AdService _instance = AdService._();
  static AdService get instance => _instance;

  AdAudioCallback? _onAdOpened;
  AdAudioCallback? _onAdClosed;
  bool _adOpen = false;
  bool _gameplayActive = false;
  Future<void>? _initialization;

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    try {
      await crazygames.initialize();
    } catch (error, stackTrace) {
      debugPrint('CrazyGames SDK initialization unavailable: $error\\n$stackTrace');
    }
  }

  void showBannerAd(BuildContext context) {}
  Widget buildBannerAd(BuildContext context) => const SizedBox.shrink();

  Future<void> showMidgameAd() async {
    await initialize();
    try {
      await crazygames.requestMidgame(
        onStarted: notifyAdOpened,
        onFinished: notifyAdClosed,
        onError: notifyAdClosed,
      );
    } catch (error, stackTrace) {
      debugPrint('CrazyGames midgame ad failed: $error\\n$stackTrace');
      notifyAdClosed();
    }
  }

  Future<bool> showRewardedAd() async {
    await initialize();
    try {
      return await crazygames.requestRewarded(
        onStarted: notifyAdOpened,
        onFinished: notifyAdClosed,
        onError: notifyAdClosed,
      );
    } catch (error, stackTrace) {
      debugPrint('CrazyGames rewarded ad failed: $error\\n$stackTrace');
      notifyAdClosed();
      return false;
    }
  }

  void setGameplayActive(bool active) {
    if (_gameplayActive == active) return;
    _gameplayActive = active;
    if (active) {
      crazygames.gameplayStart();
    } else {
      crazygames.gameplayStop();
    }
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
    if (_adOpen) return;
    _adOpen = true;
    _onAdOpened?.call();
  }

  void notifyAdClosed() {
    if (!_adOpen) return;
    _adOpen = false;
    _onAdClosed?.call();
  }

  void dispose() {
    if (_gameplayActive) {
      _gameplayActive = false;
      crazygames.gameplayStop();
    }
    notifyAdClosed();
  }
}
