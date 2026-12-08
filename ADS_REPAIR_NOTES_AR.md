# Snake Battle — إصلاحات الإعلانات والصوت

## اختيار مزود الإعلانات

- مزود الإنتاج الافتراضي هو Yandex Mobile Ads المباشر عبر الحزمة الرسمية `yandex_mobileads`.
- تم تنفيذ تحميل وعرض Banner وInterstitial وRewarded باستخدام واجهات SDK الفعلية.
- لا تُمنح مكافأة اللعبة إلا بعد callback `onRewarded` من Yandex.
- يعاد تحميل الإعلانات بعد الإغلاق، مع إعادة محاولة متباعدة عند فشل التحميل.
- يبقى AdMob متاحاً كخيار مستقل عبر `--dart-define=AD_PROVIDER=admob`.
- معرف تطبيق Yandex المؤكد: `20277709`.
- App Open المؤكد: `R-M-20277709-5`.
- Rewarded المؤكد من لوحة المستخدم: `R-M-20277709-4`.
- Feed المؤكد: `R-M-20277709-6` (غير موضوع حالياً داخل اللعبة).
- Banner المؤكد: `R-M-20277709-2`.
- Interstitial المؤكد: `R-M-20277709-3`.
- Banner is positioned at the top of the gameplay screen.
- Google UMP gates AdMob builds only. Direct Yandex requests are not blocked by Google's UMP state; configure Yandex privacy/data policies separately according to Yandex requirements.
- AdMob App Open is implemented with foreground handling and a four-hour cache limit.

## بناء نسخة Yandex مع الحفاظ على معرّف التطبيق المنشور

يستخدم flavor المسمى `yandex` معرّف التطبيق الحالي نفسه:
`com.karim971210.snake_battle.admob`.

```bash
flutter pub get
flutter test
flutter analyze
flutter build apk --release --flavor yandex
```

لبناء نسخة AdMob بدلاً من Yandex:
`flutter build apk --release --flavor admob --dart-define=AD_PROVIDER=admob`

لبناء نسخة بلا إعلانات:
`flutter build apk --release --flavor noads --dart-define=AD_PROVIDER=none`

## معرّفات AdMob

- App ID: `ca-app-pub-1727125738804934~8565035006`
- Banner: `ca-app-pub-1727125738804934/1437801137`
- Interstitial: `ca-app-pub-1727125738804934/9863086065`
- Rewarded: `ca-app-pub-1727125738804934/7232606183`
- App Open: `ca-app-pub-1727125738804934/8884599206`
- Native Advanced: `ca-app-pub-1727125738804934/1549481772` (registered in AdMob; no native placement is currently rendered in the game).

لا تشغّل GitHub Actions قبل إكمال الفحص المحلي والتحقق على الجهاز. يجب أن يكون ملف التوقيع الأصلي نفسه موجوداً في `android/key.properties` وملف keystore الأصلي.

## ملف app-ads.txt للموقع

- فحص ملف الجذر في مستودع موقع المطور `53506658/53506658` أظهر سطر AdMob فقط وتعليقاً باسم تطبيق Yandex قديم؛ لا يوجد فيه سطر بائع Yandex فعلي لتطبيق Snake Battle.
- ملف `android/app/src/main/assets/app-ads.txt` داخل التطبيق يحتوي سطر AdMob فقط، لكنه لا يغني عن نشر الملف على جذر موقع المطور.
- لا يجوز اختراع معرّف الشريك. نزّل السطور الدقيقة من Yandex Advertising Network عبر Settings → General → app-ads.txt، ثم أضفها إلى ملف الموقع الحالي دون حذف سطر AdMob، وأرسل الملف للتحقق.
- توضح Yandex أن غياب الملف ليس مانعاً مطلقاً لعرض إعلاناتها المباشرة، لكنه قد يقلل الطلب من بعض شركاء DSP. راجع الحالة في لوحة Yandex بعد النشر.

## الصوت

يبدأ تشغيل `assets/audio/music.mp3` عند تهيئة شاشة اللعب إذا كان الصوت مفعلاً. تبقى مؤثرات الأكل والموت منفصلة.

## الموافقة والخصوصية

- يطلب التطبيق تحديث حالة UMP عند تشغيل نسخة AdMob قبل تهيئة Google Mobile Ads.
- لا يبدأ طلب AdMob إلا عندما تسمح حالة الموافقة.
- لا يُحجب Yandex المباشر بسبب تعذر تحديث موافقة Google UMP.
- يجب إنشاء رسائل الخصوصية المناسبة في AdMob > Privacy & messaging؛ وجود الكود وحده لا ينشئ الرسائل في لوحة التحكم.

## حدود التحقق

تعديلات المصدر لا تعني أن APK قد بُني أو اختُبر. يجب تشغيل أوامر Flutter أعلاه على جهاز البناء، ثم اختبار ظهور Yandex فعلياً ومراجعة Logcat بحثاً عن `Yandex Ads` ورسائل تحميل Banner وInterstitial وRewarded. لا يمكن تأكيد تعبئة الإعلانات أو توفر حملة في حساب Yandex بمجرد نجاح تهيئة SDK.

## مراجعة المصدر الإضافية — 8 ديسمبر 2026

- أصبحت طلبات AdMob تنتظر اكتمال UMP والسماح بطلب الإعلانات قبل تهيئة Google Mobile Ads. أما Yandex المباشر فلا يُحجب بسبب تعذر تحديث موافقة Google UMP.
- تم خفض فك ترميز صور الخلفيات المصغرة في المتجر إلى `512×256`، وتقليل فك ترميز الصور المتزامن، لتخفيف ضغط الذاكرة.
- تم تخزين ColorFilter وإزالة قوائم نقاط وسيطة كبيرة تُنشأ في كل إطار من رسم اللعبة والخريطة المصغرة.
- تم تصحيح ملف خلفية City إلى `assets/background/3.jpg`.
- أُضيف حفظ واستعادة العملات والنتيجة القياسية والإعدادات والعناصر المفتوحة في المتجر باستخدام SharedPreferences، مع اختبارات استعادة البيانات وحفظها.
- تبقى مكافأة الفيديو في رصيد `coins`، وهو الرصيد الذي يستخدمه المتجر؛ لا تُضاف إلى نقاط Score.
- تم تثبيت معرّفات Yandex الخمسة كما أرسلها المستخدم من لوحة التحكم: Banner `R-M-20277709-2`، Interstitial `R-M-20277709-3`، Rewarded `R-M-20277709-4`، App Open `R-M-20277709-5`، Feed `R-M-20277709-6`؛ كما تم تحديث اختبار الإعدادات ليتحقق من جميعها.

هذه تعديلات مصدر محفوظة، وليست إثباتاً على نجاح البناء أو التشغيل. لا يُعلن الجاهزية الإنتاجية قبل بناء APK محلياً واختبار فتح التطبيق واللعب والمتجر وظهور إعلانات Yandex وإكمال الإعلان المكافئ على جهاز فعلي، مع مراجعة سجل SDK.
