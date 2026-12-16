import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

import 'ad_service.dart';
import 'yandex_mediation_config.dart';

/// Direct Yandex App Open fallback for regions where AdMob has no fill.
/// Yandex App Open is not available as an AdMob Custom Event format.
class YandexAppOpenFallback {
  YandexAppOpenFallback._();

  static bool _isLoadingOrShowing = false;

  static Future<void> loadAndShow() async {
    // AppGallery release: app-open ads are intentionally disabled.
    debugPrint('[YandexAdsFallback] App-open ads disabled for AppGallery.');
  }
}
