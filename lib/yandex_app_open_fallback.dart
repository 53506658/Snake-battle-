import 'dart:async';

import 'package:flutter/foundation.dart';

/// Direct Yandex App Open fallback for regions where AdMob has no fill.
/// Yandex App Open is not available as an AdMob Custom Event format.
class YandexAppOpenFallback {
  YandexAppOpenFallback._();

  static Future<void> loadAndShow() async {
    // AppGallery release: app-open ads are intentionally disabled.
    debugPrint('[YandexAdsFallback] App-open ads disabled for AppGallery.');
  }
}
