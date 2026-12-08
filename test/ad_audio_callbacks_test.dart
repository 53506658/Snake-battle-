import 'package:flutter_test/flutter_test.dart';
import 'package:snake_battle/ad_service.dart';

void main() {
  test('Google UMP gating follows the selected ad provider', () {
    expect(
      AdService.requiresGoogleConsent,
      AdService.configuredProvider == 'admob',
    );
    expect(
      <String>{'yandex', 'admob', 'none'}.contains(
        AdService.configuredProvider,
      ),
      isTrue,
    );
  });

  test('ad open and close events notify audio listeners once per transition',
      () {
    final service = AdService.instance;
    var pauseCount = 0;
    var resumeCount = 0;
    service.setAdAudioCallbacks(
      onAdOpened: () => pauseCount++,
      onAdClosed: () => resumeCount++,
    );
    addTearDown(service.clearAdAudioCallbacks);

    service.notifyAdOpened();
    service.notifyAdOpened();
    service.notifyAdClosed();
    service.notifyAdClosed();

    expect(pauseCount, 1);
    expect(resumeCount, 1);
  });
}
