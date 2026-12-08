# Snake Battle — إصلاحات الإعلانات والصوت

## اختيار مزود الإعلانات

- مسار الإنتاج الموحد هو Yandex Mobile Ads عبر الحزمة الرسمية yandex_mobileads.
- نسخة Android بنكهة yandex تضيف الاعتماد الرسمي الموحد Yandex Mediation 8.7.0.0، بما فيه محوّلات الشبكات المدعومة ومنها Google AdMob.
- تُرسل اللعبة طلبات الإعلانات عبر مواضع Yandex؛ وتختار Yandex Mediation مصدر الطلب (Yandex أو AdMob أو شبكة أخرى مفعّلة) وفق إعدادات لوحة Yandex.
- تم تنفيذ تحميل وعرض Banner وInterstitial وRewarded باستخدام واجهات Yandex SDK الفعلية.
- لا تُمنح مكافأة اللعبة إلا بعد callback onRewarded من Yandex.
- يعاد تحميل الإعلانات بعد الإغلاق، مع إعادة محاولة متباعدة عند فشل التحميل.
- بقاء Google Mobile Ads Flutter plugin يحافظ على UMP وواجهة خيارات الخصوصية، بينما لا تُستخدم وحدات AdMob المباشرة كبديل عن مواضع Yandex في مسار yandex الموحّد.
- معرف تطبيق Yandex: 20277709.
- Banner: R-M-20277709-2.
- Interstitial: R-M-20277709-3.
- Rewarded: R-M-20277709-4.
- App Open: R-M-20277709-5.
- Feed: R-M-20277709-6 (not a native ad unit; registered but not currently placed in the game).
- Banner is positioned at the top of the gameplay screen.
- UMP consent is refreshed at each mobile app launch; both Yandex and AdMob requests wait for `canRequestAds()`.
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

ملاحظة: لا حاجة إلى بناء APK منفصل لـ AdMob. نسخة yandex الواحدة تتضمن محوّلات Yandex Mediation، ومنها Google AdMob. يجب تفعيل Google AdMob adapter وإضافة حساب/تطبيق AdMob ومصادر الطلب المناسبة من لوحة Yandex Mediation؛ وجود المحوّل داخل APK وحده لا يفعّل الشبكة تلقائياً.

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

- أصبحت طلبات Banner وInterstitial وRewarded تنتظر اكتمال UMP والسماح بطلب الإعلانات وتهيئة المزود المختار؛ هذا يمنع ضياع طلب اللافتة إذا فُتحت شاشة اللعب قبل انتهاء تهيئة الإعلانات.
- تم خفض فك ترميز صور الخلفيات المصغرة في المتجر إلى 512×256 بدلاً من فك الصور الأصلية متعددة الميغابايت، لتقليل ضغط الذاكرة.
- تم تخزين ColorFilter الخاصة بألوان الثعابين وإزالة قوائم نقاط وسيطة كبيرة تُنشأ في كل إطار من رسم اللعبة والخريطة المصغرة.
- تم تصحيح ملف خلفية City إلى assets/background/3.jpg.
- تبقى مكافأة الفيديو في رصيد coins، وهو الرصيد الذي يستخدمه المتجر؛ لا تُضاف إلى نقاط Score.

هذه تعديلات مصدر محفوظة في main، وليست إثباتاً على نجاح البناء أو التشغيل. لا يُعلن الجاهزية الإنتاجية قبل بناء APK محلياً واختبار فتح التطبيق واللعب والمتجر وظهور إعلانات Yandex وإكمال الإعلان المكافئ على جهاز فعلي، مع مراجعة سجل SDK.


## مسار الوساطة الموحد — 8 ديسمبر 2026

- Android يضيف مستودع Yandex Maven الرسمي.
- Android app يضيف `com.yandex.android:mobileads-mediation:8.7.0.0` إلى `yandexImplementation` فقط، وبذلك يدخل المحوّل في APK الإنتاج المبني بـ `--flavor yandex` دون تحميل حزمة الوساطة على flavor noads.
- معرّف Google AdMob للتطبيق موجود مسبقاً في AndroidManifest عبر `@string/google_app_id`.
- إعداد شبكة AdMob ومصادر الطلب يتم في لوحة Yandex Mediation؛ لا تُستعمل وحدات AdMob المباشرة كبديل عن مواضع Yandex في هذا المسار.
- ما زال يلزم سحب التحديث وتشغيل `flutter pub get` ثم اختبارات وبناء APK محلياً؛ لم يُنفذ بناء Android أو اختبار جهاز من GitHub.
