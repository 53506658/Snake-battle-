import 'package:flutter/material.dart';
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
  testWidgets('banner slot rebuilds when the asynchronous provider changes',
      (tester) async {
    final service = AdService.instance;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => service.buildBannerAd(context),
        ),
      ),
    );
    expect(find.text('provider-banner'), findsNothing);

    service.setAdService(_BannerTestAdService());
    await tester.pump();
    expect(find.text('provider-banner'), findsOneWidget);

    service.setAdService(NoAdService());
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class _BannerTestAdService extends BaseAdService {
  @override
  Future<void> initialize() async {}

  @override
  void showBannerAd(BuildContext context) {}

  @override
  Widget buildBannerAd(BuildContext context) => const Text('provider-banner');

  @override
  void showInterstitialAd() {}

  @override
  Future<bool> showRewardedAd() async => false;

  @override
  void dispose() {}
}
