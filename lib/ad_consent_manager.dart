import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Coordinates Google UMP consent before any mobile ad provider is started.
class AdConsentManager {
  AdConsentManager._();

  static Future<bool>? _requestFuture;
  static bool _canRequestAds = false;
  static bool _privacyOptionsRequired = false;

  static bool get canRequestAds => _canRequestAds;
  static bool get privacyOptionsRequired => _privacyOptionsRequired;

  static Future<bool> requestConsent() {
    if (kIsWeb) return Future<bool>.value(true);
    return _requestFuture ??= _requestConsent();
  }

  static Future<bool> _requestConsent() async {
    final completed = Completer<void>();
    Timer? updateTimeout;
    var updateResolved = false;

    void finishAfterRefresh() {
      unawaited(() async {
        await _refreshState();
        if (!completed.isCompleted) completed.complete();
      }());
    }

    void finishWithoutGoogleResponse() {
      if (updateResolved || completed.isCompleted) return;
      updateResolved = true;
      updateTimeout?.cancel();
      unawaited(() async {
        await _refreshState();
        // A missing/failed Google response is not proof of consent, even if
        // an old cached status exists. Route this launch to Yandex instead.
        _canRequestAds = false;
        if (!completed.isCompleted) completed.complete();
      }());
    }

    try {
      updateTimeout = Timer(const Duration(seconds: 8), () {
        debugPrint('[AdsConsent] Google consent-info update timed out; using Yandex fallback.');
        finishWithoutGoogleResponse();
      });
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          if (updateResolved || completed.isCompleted) return;
          updateResolved = true;
          updateTimeout?.cancel();
          try {
            ConsentForm.loadAndShowConsentFormIfRequired((formError) {
              if (formError != null) {
                debugPrint(
                  '[AdsConsent] Consent form failed: ${formError.errorCode} '
                  '${formError.message}',
                );
              }
              finishAfterRefresh();
            });
          } catch (error, stackTrace) {
            debugPrint(
              '[AdsConsent] Consent form could not be presented: '
              '$error\\n$stackTrace',
            );
            finishAfterRefresh();
          }
        },
        (error) {
          if (updateResolved || completed.isCompleted) return;
          updateResolved = true;
          updateTimeout?.cancel();
          debugPrint(
            '[AdsConsent] Consent information update failed: '
            '${error.errorCode} ${error.message}',
          );
          finishWithoutGoogleResponse();
        },
      );
    } catch (error, stackTrace) {
      debugPrint('[AdsConsent] Consent flow failed: $error\n$stackTrace');
      finishWithoutGoogleResponse();
    }

    await completed.future;
    debugPrint(
      '[AdsConsent] canRequestAds=$_canRequestAds; '
      'privacyOptionsRequired=$_privacyOptionsRequired',
    );
    return _canRequestAds;
  }

  static Future<void> _refreshState() async {
    try {
      _canRequestAds = await ConsentInformation.instance.canRequestAds();
      _privacyOptionsRequired =
          await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
              PrivacyOptionsRequirementStatus.required;
    } catch (error, stackTrace) {
      _canRequestAds = false;
      _privacyOptionsRequired = false;
      debugPrint('[AdsConsent] Consent status check failed: $error\n$stackTrace');
    }
  }

  static Future<bool> showPrivacyOptionsForm() async {
    if (kIsWeb) return true;
    final completed = Completer<void>();

    void finishAfterRefresh() {
      unawaited(() async {
        await _refreshState();
        if (!completed.isCompleted) completed.complete();
      }());
    }

    try {
      ConsentForm.showPrivacyOptionsForm((formError) {
        if (formError != null) {
          debugPrint(
            '[AdsConsent] Privacy options form failed: '
            '${formError.errorCode} ${formError.message}',
          );
        }
        finishAfterRefresh();
      });
    } catch (error, stackTrace) {
      debugPrint('[AdsConsent] Privacy options failed: $error\n$stackTrace');
      finishAfterRefresh();
    }

    await completed.future;
    return _canRequestAds;
  }

  static Future<bool> refreshPrivacyOptionsRequirement() async {
    if (kIsWeb) return false;
    try {
      _privacyOptionsRequired =
          await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
              PrivacyOptionsRequirementStatus.required;
    } catch (error) {
      debugPrint('[AdsConsent] Privacy options status failed: $error');
      _privacyOptionsRequired = false;
    }
    return _privacyOptionsRequired;
  }
}
