import 'dart:js_interop';

@JS('initializeGameDistribution')
external JSPromise<JSAny?> _initializeGameDistribution();

@JS('showGameDistributionAd')
external JSPromise<JSBoolean> _showGameDistributionAd(JSBoolean rewarded);

Future<void> initialize() async {
  await _initializeGameDistribution().toDart;
}



Future<bool> showRewardedAd() async {
  return (await _showGameDistributionAd(true.toJS).toDart).toDart;
}
