# Snake Battle — إصلاحات الإعلانات والصوت

## اختيار مزود الإعلانات

- مزود الإنتاج الافتراضي هو Yandex Mobile Ads المباشر عبر الحزمة الرسمية yandex_mobileads، وليس محوّلات AdMob اليدوية.
- تم تنفيذ تحميل وعرض Banner وInterstitial وRewarded باستخدام واجهات SDK الفعلية.
- لا تُمنح مكافأة اللعبة إلا بعد callback onRewarded من Yandex.
- يعاد تحميل الإعلانات بعد الإغلاق، مع إعادة محاولة متباعدة عند فشل التحميل.
- يبقى AdMob متاحاً كخيار مستقل عبر --dart-define=AD_PROVIDER=admob.
- معرف تطبيق Yandex: 20277709.
- Banner: R-M-20277709-2.
- Interstitial: R-M-20277709-3.
- Rewarded: R-M-20277709-4.
- App Open: R-M-20277709-5.
- Feed: R-M-20277709-6 (not a native ad unit; registered but not currently placed in the game).
- Banner is positioned at the top of the gameplay screen.
- UMP consent is refreshed at each mobile app launch for AdMob builds. Direct Yandex requests are not blocked by Google's UMP state; configure Yandex privacy/data policies separately according to Yandex requirements.
- A Privacy options entry point is shown in Settings when UMP requires it.
- AdMob App Open is implemented with foreground handling and a four-hour cache limit.

## بناء نسخة Yandex مع الحفاظ على معرّف التطبيق المنشور

يستخدم flavor المسمى yandex معرّف التطبيق الحالي نفسه:
com.karim971210.snake_battle.admob.

الأوامر:
flutter pub get
flutter test
flutter analyze
flutter build apk --release --flavor yandex

لبناء نسخة AdMob بدلاً من Yandex:
`flutter build apk --release --flavor admob --dart-define=AD_PROVIDER=admob`

لبناء نسخة بلا إعلانات:
`flutter build apk --release --flavor noads --dart-define=AD_PROVIDER=none`

معرّفات AdMob:
- App ID: ca-app-pub-1727125738804934~8565035006
- Banner: ca-app-pub-1727125738804934/1437801137
- Interstitial: ca-app-pub-1727125738804934/9863086065
- Rewarded: ca-app-pub-1727125738804934/7232606183
- App Open: ca-app-pub-1727125738804934/8884599206
- Native Advanced: ca-app-pub-1727125738804934/1549481772 (registered in AdMob; no native placement is currently rendered in the game).

ملف APK المتوقع:
build/app/outputs/flutter-apk/app-yandex-release.apk

لا تشغّل GitHub Actions قبل إكمال الفحص المحلي والتحقق على الجهاز. يجب أن يكون ملف التوقيع الأصلي نفسه موجوداً في android/key.properties وملف keystore الأصلي.

## الصوت

يبدأ تشغيل assets/audio/music.mp3 عند تهيئة شاشة اللعب إذا كان الصوت مفعلاً، بدلاً من انتظار أول تغيير لاتجاه الثعبان. تبقى مؤثرات الأكل والموت منفصلة.

## الموافقة والخصوصية

- يطلب التطبيق تحديث حالة UMP عند كل تشغيل قبل تهيئة Yandex أو AdMob.
- لا يبدأ أي طلب إعلان إلا عندما تسمح `canRequestAds()`.
- يظهر خيار Privacy options داخل Settings عندما تكون حالة UMP هي `required`.
- يجب إنشاء رسائل الخصوصية المناسبة في AdMob > Privacy & messaging؛ وجود الكود وحده لا ينشئ الرسائل في لوحة التحكم.

## حدود التحقق

تعديلات المصدر لا تعني أن APK قد بُني أو اختُبر. يجب تشغيل أوامر Flutter أعلاه على جهاز البناء، ثم اختبار ظهور Yandex فعلياً ومراجعة Logcat بحثاً عن YandexAds ورسائل تحميل Banner وInterstitial وRewarded. لا يمكن تأكيد تعبئة الإعلانات أو توفر حملة في حساب Yandex بمجرد نجاح تهيئة SDK.


## مراجعة المصدر الإضافية — 8 ديسمبر 2026

- أصبحت طلبات AdMob تنتظر اكتمال UMP والسماح بطلب الإعلانات قبل تهيئة Google Mobile Ads. أما Yandex المباشر فلا يُحجب بسبب تعذر تحديث موافقة Google UMP، حتى لا تتوقف إعلانات Yandex في إصدار روسيا.
- تم خفض فك ترميز صور الخلفيات المصغرة في المتجر إلى 512×256 بدلاً من فك الصور الأصلية متعددة الميغابايت، لتقليل ضغط الذاكرة.
- تم تخزين ColorFilter الخاصة بألوان الثعابين وإزالة قوائم نقاط وسيطة كبيرة تُنشأ في كل إطار من رسم اللعبة والخريطة المصغرة.
- تم تصحيح ملف خلفية City إلى assets/background/3.jpg.
- أُضيف حفظ واستعادة العملات والنتيجة القياسية والإعدادات والعناصر المفتوحة في المتجر باستخدام SharedPreferences، مع اختبار استعادة البيانات وحفظها.
- تبقى مكافأة الفيديو في رصيد coins، وهو الرصيد الذي يستخدمه المتجر؛ لا تُضاف إلى نقاط Score.

هذه تعديلات مصدر محفوظة في main، وليست إثباتاً على نجاح البناء أو التشغيل. لا يُعلن الجاهزية الإنتاجية قبل بناء APK محلياً واختبار فتح التطبيق واللعب والمتجر وظهور إعلانات Yandex وإكمال الإعلان المكافئ على جهاز فعلي، مع مراجعة سجل SDK.
