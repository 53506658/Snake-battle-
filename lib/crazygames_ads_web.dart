import 'dart:js_interop';

@JS('CrazyGamesBridge.init')
external JSPromise<JSAny?> _initSdk();

@JS('CrazyGamesBridge.requestMidgame')
external JSPromise<JSAny?> _requestMidgame(
  JSFunction onStarted,
  JSFunction onFinished,
  JSFunction onError,
);

@JS('CrazyGamesBridge.requestRewarded')
external JSPromise<JSBoolean> _requestRewarded(
  JSFunction onStarted,
  JSFunction onFinished,
  JSFunction onError,
);

@JS('CrazyGamesBridge.gameplayStart')
external void _gameplayStart();

@JS('CrazyGamesBridge.gameplayStop')
external void _gameplayStop();

Future<void> initialize() async {
  await _initSdk().toDart;
}

Future<void> requestMidgame({
  required void Function() onStarted,
  required void Function() onFinished,
  required void Function() onError,
}) async {
  await _requestMidgame(
    onStarted.toJS,
    onFinished.toJS,
    onError.toJS,
  ).toDart;
}

Future<bool> requestRewarded({
  required void Function() onStarted,
  required void Function() onFinished,
  required void Function() onError,
}) async {
  final result = await _requestRewarded(
    onStarted.toJS,
    onFinished.toJS,
    onError.toJS,
  ).toDart;
  return result.toDart;
}

void gameplayStart() => _gameplayStart();
void gameplayStop() => _gameplayStop();
