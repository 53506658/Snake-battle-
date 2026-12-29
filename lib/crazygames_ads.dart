import 'crazygames_ads_stub.dart'
    if (dart.library.js_interop) 'crazygames_ads_web.dart'
    as implementation;

Future<void> initialize() => implementation.initialize();

Future<void> requestMidgame({
  required void Function() onStarted,
  required void Function() onFinished,
  required void Function() onError,
}) => implementation.requestMidgame(
  onStarted: onStarted,
  onFinished: onFinished,
  onError: onError,
);

Future<bool> requestRewarded({
  required void Function() onStarted,
  required void Function() onFinished,
  required void Function() onError,
}) => implementation.requestRewarded(
  onStarted: onStarted,
  onFinished: onFinished,
  onError: onError,
);

void gameplayStart() => implementation.gameplayStart();
void gameplayStop() => implementation.gameplayStop();
