Future<void> initialize() async {}

Future<void> requestMidgame({
  required void Function() onStarted,
  required void Function() onFinished,
  required void Function() onError,
}) async {}

Future<bool> requestRewarded({
  required void Function() onStarted,
  required void Function() onFinished,
  required void Function() onError,
}) async => false;

void gameplayStart() {}
void gameplayStop() {}
