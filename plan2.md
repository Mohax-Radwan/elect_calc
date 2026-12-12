# خطة 2: تطوير تطبيق "كيلو وات"

> **تعليمات لكلود (اقرأها الأول):**
> 1. اقرأ الملف ده كله. وبعدين شوف في خطوتك قسم **"ارفع لي"**: لو الملفات دي مش مرفوعة قدامك في الشات، اطلبها من المستخدم **قبل ما تكتب أي كود** (متفترضش شكلها).
> 2. نفّذ **أول خطوة مش متعلّمة `[x]`** بس، ومتعملش خطوتين مع بعض.
> 3. اكتب الكود كامل للملفات اللي اتغيّرت (مش snippets) عشان المستخدم ينسخ ويلزق. **استثناء:** لو الملف أطول من حوالي 300 سطر والتعديل عليه كتير، قسّم الخطوة لنصّين (أ / ب) في الخطة نفسها، وخلّص النص الأول بس.
> 4. لو الخطوة محتاجة أمر في الترمنال (`flutter pub add`, `build_runner`...) أو تعديل في ملفات النظام (AndroidManifest, Info.plist, build.gradle) اكتب الأمر أو السطر بالظبط وقول المستخدم يحطه فين.
> 5. لو هتستخدم باكدج أو API ممكن يكون اتغيّر (أسماء موديلات Gemini، إصدارات الباكدجات، شكل الـ API)، دوّر في الدوكيومنتيشن الأول بدل ما تعتمد على الذاكرة.
> 6. بعد ما تخلص: علّم الخطوة `[x]` واكتب سطر قصير تحت "سجل التقدم" فيه إيه اللي اتغيّر والملفات الجديدة، وإيه اللي المستخدم لازم يعمله يدوي.
> 7. وقّف واستنى المستخدم يقولك كمّل.
> 8. متضيفش مكتبة state management تانية. كمّل بـ Cubit.

---

## معلومات ثابتة عن المشروع (متغيّرش فيها)

- اسم الأبليكيشن الجديد: **كيلو وات** (بالإنجليزي مقترح "Kilowatt"). كان اسمه "حاسبة الكهرباء".
- Flutter + **Cubit** (`flutter_bloc`) + Firebase Auth + Cloud Firestore. التصميم Material 3، لون أساسي teal.
- ألوان اللوجو: تيل غامق `#0A5455` إلى `#068679`، تيل فاتح للتفاصيل، وبرتقالي `#F9820C` / `#FBA41F` كلون تنبيه.
- الحساب **دايمًا بنظام الشرائح** (`ElectricityTariffCalculator`). مفيش اختيار نوع عداد.
- Firestore: `users/{uid}` (email, createdAt, monthlyBudget, settings) و `users/{uid}/readings/{id}` و `users/{uid}/appliances/{id}`.
- الإعدادات اللي على مستوى الجهاز (الثيم واللغة) **مش بتتخزن في Firestore**. بتتخزن محلياً في Hive، عشان تشتغل قبل تسجيل الدخول.
- النصوص الحالية كلها عربي مصري ومكتوبة جوه الكود. هتتنقل لملفات ترجمة في الخطوات 16 - 24.
- الأرقام والتواريخ تفضل **بأرقام لاتينية (0-9)** في اللغتين.

## الملفات الحالية (بعد الخطة الأولى)

- `main.dart` (فيه `AuthGate` و `MainNavigationScreen` و BlocListener للإشعارات)
- `cubit/electricity_cubit.dart`
- `models/app_models.dart` (`MeterRecord`, `ApplianceItem`, `UserSettings`, `TariffBreakdown`, `ElectricityTariffCalculator`)
- `core/period_calculator.dart`
- `core/constants/api_keys.dart` (في .gitignore)
- `services/gemini_ocr_service.dart`, `services/notification_service.dart`
- `widgets/voice_and_ocr_inputs.dart` (`SmartInputSuffixButtons`, `InputAssistUtils`), `widgets/add_reading_sheet.dart`, `widgets/spike_banner.dart`, `widgets/tier_alert_banner.dart`
- `screens/`: `auth_screens`, `onboarding_screen`, `home_screen`, `readings_history_screen`, `charts_and_budget_screen`, `appliances_screen`, `profile_screen`

## اللي اتعمل في الخطة الأولى (plan.md) - كله خلص

- [x] 0: نقل مفتاح Gemini لملف خارج الـ git
- [x] 1 - 2: `UserSettings` وتخزينها في الـ Cubit
- [x] 3: شاشة الإعدادات الأولية (Onboarding)
- [x] 4 - 5: حسابات الدورة والشاشة الرئيسية
- [x] 6 - 8: إضافة قراءة بالقراءة الحالية بس، التصفير/تغيير العداد، سجل القراءات (تعديل وحذف)
- [x] 9 - 11: مقارنة الدورات، توزيع الاستهلاك اليومي، الميزانية على التوقع
- [x] 12 - 13: اكتشاف القفزات وتنبيه الشريحة جوه الأبليكيشن
- [x] 14: إعدادات الحساب من شاشة حسابي
- [x] 15: الإشعارات المحلية (تذكير + تنبيه شريحة)
- [x] 16: تنضيف ومراجعة نهائية

---

## المرحلة أ: إصلاحات الإدخال (OCR + الصوت + الكيبورد)

### [x] الخطوة 1: إلغاء التركيز لما اليوزر يضغط برّه الـ TextField
**ارفع لي:** `main.dart`
- في `MaterialApp.builder` لُفّ الـ child بـ `Listener` أو `GestureDetector(behavior: HitTestBehavior.translucent)` بيعمل `FocusManager.instance.primaryFocus?.unfocus()` لما اليوزر يضغط على أي مكان فاضي.
- لازم يشتغل جوه الـ Dialogs والـ Bottom Sheets كمان (دي بتتفتح جوه الـ Navigator اللي تحت الـ builder فالمفروض تتغطى). اتأكد من ده.
- متكسرش الضغط على الأزرار أو الـ scroll. لو الـ GestureDetector بيعمل مشكلة استخدم `Listener(onPointerDown)`.
- هتتنقل نفس الفكرة لـ `MaterialApp.router` في الخطوة 12.

### [x] الخطوة 2: زرار OCR في نافذة تعديل القراءة
**ارفع لي:** `screens/readings_history_screen.dart`, `widgets/voice_and_ocr_inputs.dart`
- في `_EditReadingDialog` الـ `SmartInputSuffixButtons` متعمله `enableOcr: false`. شيل ده عشان الـ OCR يشتغل.
- راجع كل أماكن استخدام `SmartInputSuffixButtons` (Onboarding، إضافة قراءة، تعديل قراءة) وتأكد إن الاتنين (صوت و OCR) ظاهرين في الكل.

### [x] الخطوة 3: رسائل الخطأ تظهر فوق الـ Bottom Sheet
**ارفع لي:** `widgets/voice_and_ocr_inputs.dart`
- المشكلة: الـ SnackBar بيظهر ورا الـ Bottom Sheet فاليوزر مبيشوفوش.
- الحل: كل رسائل الـ OCR والصوت (مفيش أرقام، خطأ في الاتصال، timeout، الخدمة مش متاحة) تتعرض في `AlertDialog` صغير (`showDialog` بـ `useRootNavigator: true`) فيه رسالة واضحة وزر "تمام"، ولو الخطأ OCR زر "حاول تاني".
- وقت الـ OCR نفسه اعرض Dialog تحميل مودال فيه "جاري قراءة العداد..." وزر "إلغاء" (يلغي الطلب بـ `CancelToken` من Dio). اقفله في `finally`.
- لو الطلب عدّى 20 ثانية اعرض رسالة "الأمر أخد وقت" مع خيارين: حاول تاني / اكتب الرقم بنفسك.
- اجعل الرسائل في دالة واحدة (مثلاً `_showMessageDialog`) عشان تتحوّل لـ `tr()` بسهولة في الخطوة 23.

### [x] الخطوة 4: تسريع الـ OCR
**ارفع لي:** `services/gemini_ocr_service.dart`, `widgets/voice_and_ocr_inputs.dart`
- السبب الأرجح للبطء: صورة كبيرة، والموديل بيعمل "تفكير" (thinking) قبل الرد، وبرومبت طويل.
- قلّل حجم الصورة قبل الإرسال (مثلاً `maxWidth` حوالي 1024 و `imageQuality` حوالي 70 في `pickImage`، أو ضغط إضافي بـ `flutter_image_compress` لو لازم). متقلّلش لدرجة تخلي الأرقام مش مقروءة.
- في `generationConfig` عطّل أو قلّل الـ thinking (اسم الباراميتر بيختلف حسب الموديل: `thinkingConfig`... **دوّر في دوكيومنتيشن Gemini للموديل المستخدم**)، وحط `maxOutputTokens` صغير (حوالي 64)، و `mediaResolution` منخفض لو متاح.
- اختصر البرومبت (جملة أو اتنين). جرّب موديل أخف (flash-lite أو الأحدث المتاح) لو ده بيسرّع من غير ما يضعف الدقة.
- قصّر الـ timeouts (connect/receive) وخلّي رسالة الـ timeout واضحة (مربوطة بالخطوة 3).
- اكتب للمستخدم الوقت التقريبي قبل/بعد، ولو عايزه يقيس هو: يطبع `Stopwatch` في الـ debug log.

### [x] الخطوة 5: الميكروفون - الأذونات والتشخيص
**ارفع لي:** `widgets/voice_and_ocr_inputs.dart`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist` (لو بيشتغل على iOS)
- الميكروفون حاليًا مش شغال خالص. أسباب محتملة لازم تتعالج:
  - **Android:** `RECORD_AUDIO` و `INTERNET` في الـ Manifest، وعنصر `<queries>` فيه `android.speech.RecognitionService` (لازم من Android 11).
  - **iOS:** `NSMicrophoneUsageDescription` و `NSSpeechRecognitionUsageDescription` في `Info.plist`.
  - الـ locale `ar_EG` ممكن يكون مش موجود على الجهاز. استخدم `_speech.locales()` واختار `ar_EG`، وإلا أي `ar_*`، وإلا لغة الجهاز.
  - `initialize()` بترجّع false لو الإذن اترفض أو مفيش خدمة تعرّف صوت (مثلاً مفيش Google app أو المحاكي). وضّح السبب للمستخدم بدل الرسالة العامة.
- حط `onError` يعرض سبب الخطأ فعلاً (في الـ debug log وللمستخدم بدرجة مناسبة).
- اعرض حالة الاستماع بوضوح: Dialog فيه "بسمعك... قول القراءة" والنص المسموع لحظيًا وزر "إيقاف"، يتقفل لوحده لما الكلام يخلص.
- متحطش النتيجة في الحقل إلا لما تبقى نتيجة نهائية (أو آخر نتيجة جزئية وقت الإيقاف)، واليوزر يقدر يعدّل الرقم بعدها.
- استخدم `listenFor` و `pauseFor` مناسبين، وراجع الـ API في إصدار `speech_to_text` المثبّت في `pubspec.yaml`.
- اكتب للمستخدم قايمة اختبار: على جهاز حقيقي، إذن الميكروفون، وهل Google speech service شغال.

### [ ] الخطوة 6: الميكروفون - تحويل الكلام لرقم
**ارفع لي:** `widgets/voice_and_ocr_inputs.dart`
- `InputAssistUtils.extractNumericValue` بتفهم أرقام بس. لكن محرّك الصوت العربي غالبًا بيرجّع كلمات ("ألف وميتين وخمسين").
- اعمل ملف جديد `core/spoken_number_parser.dart` فيه دالة نقية `String? parseSpokenNumber(String text)` تفهم:
  - أرقام لاتينية وعربية-هندية (٠-٩) لو المحرّك رجّعها.
  - رقم رقم: "اتنين تلاتة خمسة أربعة" ← 2354 (لو كل الكلمات آحاد أو صفر).
  - أعداد مركبة بالعامية المصرية والفصحى: واحد/اتنين/تلاتة/أربعة/خمسة/ستة/سبعة/تمانية/تسعة/عشرة/حداشر/اتناشر.../عشرين...تسعين/ميه/مية/ميتين/تلتمية.../ألف/ألفين/تلات تلاف... مع "و" العطف.
  - الكسور: "فاصلة" أو "نقطة" ثم أرقام ← 3254.5.
  - "صفر" و "زيرو".
- لو مفهمش حاجة يرجّع null ويعرض Dialog "مفهمتش الرقم، جرّب تقول الأرقام واحد واحد".
- اكتب `test/spoken_number_parser_test.dart` فيه حالات كتير، وقول المستخدم يشغّل `flutter test`.
- (في الخطوة 25 هنضيف دعم الإنجليزي لما اللغة تتغيّر.)

---

## المرحلة ب: التخزين المحلي بـ Hive

> **قرار تصميم:** حاليًا `shared_preferences` مستخدمة بس في نقل البيانات القديمة (legacy migration) جوه الـ Cubit. هنستخدم Hive لحاجتين: (1) إعدادات الجهاز (ثيم ولغة)، (2) كاش محلي للقراءات والأجهزة والإعدادات بحيث التطبيق يفتح بسرعة. Firestore بيفضل مصدر الحقيقة. بنشيل `shared_preferences` من المشروع في الخطوة 10، بس تنبّه إن `easy_localization` بتحتاجها داخليًا (انظر الخطوة 16).

### [ ] الخطوة 7: إضافة Hive وتهيئته + صندوق إعدادات الجهاز
**ارفع لي:** `pubspec.yaml`, `main.dart`
- ضيف `hive` و `hive_flutter` (و `hive_generator` و `build_runner` في dev). **دوّر الأول على pub.dev**: لو `hive_generator` القديم بيتعارض مع إصدارات `analyzer` / `build_runner` الحالية، استخدم **`hive_ce` + `hive_ce_flutter` + `hive_ce_generator`** (نفس الـ API تقريبًا)، وقول المستخدم ليه.
- ملف جديد `services/local_prefs.dart`: كلاس `LocalPrefs` (singleton) بيفتح box اسمه `prefs` فيه `themeMode` (نص: system / light / dark) و `localeCode` (نص أو null = لغة الجهاز). فيه `init()` و getters/setters.
- في `main()`: `await Hive.initFlutter()` ثم `await LocalPrefs.instance.init()` قبل `runApp`.

### [ ] الخطوة 8: Hive Adapters بالـ Generator
**ارفع لي:** `models/app_models.dart`, `pubspec.yaml`
- ضيف `part 'app_models.g.dart';` وعلّم `MeterRecord` (typeId 0) و `ApplianceItem` (typeId 1) و `UserSettings` (typeId 2) بـ `@HiveType` و `@HiveField(n)` لكل حقل. **أرقام الـ HiveField متتغيّرش بعد كده أبدًا** (اكتب ده في تعليق).
- متمسّش `toMap/fromMap` (لسه محتاجينهم لـ Firestore). متغيّرش في منطق الحساب (`ElectricityTariffCalculator`).
- قول المستخدم الخطوات بالترتيب:
  1. `flutter pub get`
  2. `dart run build_runner build --delete-conflicting-outputs`
  3. لو ظهر خطأ، يبعتهولك.
- سجّل الـ adapters في `LocalPrefs.init()` أو دالة تهيئة مركزية (`registerAdapter` مرة واحدة).

### [ ] الخطوة 9: كاش Hive جوه الـ Cubit
**ارفع لي:** `cubit/electricity_cubit.dart`, `services/local_prefs.dart`, `models/app_models.dart`
- لكل مستخدم افتح boxes باسم يحتوي الـ uid (مثلاً `readings_<uid>`, `appliances_<uid>`, `user_<uid>` للميزانية والإعدادات).
- عند تسجيل الدخول: ابعت الحالة المخزنة فورًا (لو موجودة، ومعاها `settingsLoaded = true`) عشان الشاشة الرئيسية تظهر من غير spinner. بعدها استمع لـ Firestore واكتب كل تحديث في الـ box.
- عند تسجيل الخروج: اقفل الـ boxes. عند حذف الحساب (`deleteAllUserData`): امسح الـ boxes من القرص `deleteBoxFromDisk`.
- متخليش بيانات مستخدم تظهر لمستخدم تاني أبدًا.
- لو الكود هيطلع كبير، اعمل ملف مساعد `services/local_cache.dart` (كلاس `LocalCache` بيدير الـ boxes) والـ Cubit يستخدمه.

### [ ] الخطوة 10: إزالة shared_preferences
**ارفع لي:** `cubit/electricity_cubit.dart`, `pubspec.yaml`
- امسح `_migrateLocalDataIfAny` وثوابت `_budgetKey` وأخواتها واستيراد `shared_preferences`.
- **اسأل المستخدم الأول:** هل في أي جهاز لسه عليه بيانات قديمة محلية لسه ماتنقلتش لـ Firestore؟ لو آه، نأجّل الحذف.
- امسح الباكدج من `pubspec.yaml` (`flutter pub remove shared_preferences`).

---

## المرحلة ج: التنقل بـ go_router

### [ ] الخطوة 11: ملف الـ Router والـ Redirect
**ارفع لي:** `main.dart`, `screens/auth_screens.dart`, `cubit/electricity_cubit.dart`, `pubspec.yaml`
- ضيف `go_router`. اعمل `core/router/app_router.dart` فيه أسماء المسارات كثوابت: `/splash`, `/login` (والتسجيل واستعادة كلمة السر حسب اللي موجود فعلًا في `auth_screens`), `/onboarding`, `/home`, `/readings`, `/analytics`, `/appliances`, `/profile`, `/profile/settings`.
- `/home` وأخواتها الأربعة في `StatefulShellRoute.indexedStack` (الشاشة بتحتفظ بحالتها)، والـ `NavigationBar` الحالي يتنقل لـ `ShellRoute` builder.
- الـ `redirect`: مش مسجّل دخول ← شاشات الـ auth بس. مسجّل ولسه `settingsLoaded == false` ← `/splash`. مسجّل و `onboardingDone == false` ← `/onboarding`. غير كده، لو في صفحة auth أو splash أو onboarding ← `/home`.
- `refreshListenable`: ChangeNotifier بيسمع لـ `authStateChanges` وللـ Cubit stream (`settingsLoaded`, `onboardingDone`). الـ `GoRouter` يتبني **مرة واحدة** (مش جوه `build`).
- مفيش تغيير على main.dart لسه. بس الملف الجديد، وقول للمستخدم إنه مش شغّال لحد الخطوة 12.

### [ ] الخطوة 12: توصيل الـ Router بالتطبيق وتحويل التنقل
**ارفع لي:** `main.dart`, `core/router/app_router.dart`, `screens/profile_screen.dart`, `screens/auth_screens.dart`, `screens/onboarding_screen.dart`
- حوّل `MaterialApp` لـ `MaterialApp.router` وامسح `AuthGate` و `MainNavigationScreen`. خلّي `BlocProvider` و `BlocListener` الإشعارات فوقه زي ما هم.
- حط تاني غلاف الـ unfocus من الخطوة 1 في `builder`. وسيب `Directionality` الإجباري (هيتشال في الخطوة 16).
- حوّل كل `Navigator.push/pushReplacement/pop` اللي بينقل بين **صفحات** لـ `context.push/go/pop`. اللي بيقفل `Dialog` أو `BottomSheet` يفضل `Navigator.pop`.
- زرار "إضافة قراءة" في الرئيسية لسه بيفتح `showAddReadingSheet`.
- اختبار: فتح التطبيق مسجّل/مش مسجّل، Onboarding، تغيير تاب والرجوع بزرار الباك، تسجيل خروج، حذف حساب.

---

## المرحلة د: الثيم (داكن / فاتح / حسب الجهاز)

### [ ] الخطوة 13: ثيم فاتح وداكن + ThemeCubit + زرار الاختيار
**ارفع لي:** `main.dart`, `services/local_prefs.dart`, `screens/profile_screen.dart`
- ملف `core/theme/app_theme.dart`: `lightTheme` و `darkTheme` من `ColorScheme.fromSeed` بنفس الـ seed (تيل `#0A7A6E` مقترح) و `brightness`، Material 3. ولون برتقالي من اللوجو كـ tertiary للتنبيهات.
- `ThemeExtension` اسمه `AppColors` فيه ألوان التنبيهات (warning/spike/tier: خلفية وحدود ونص) وألوان النجاح والخطر، بنسختين فاتحة وداكنة.
- `cubit/theme_cubit.dart` (`ThemeMode`) بيقرأ ويكتب في `LocalPrefs`. الافتراضي `ThemeMode.system`. ويتربط في `MaterialApp.router`: `theme`, `darkTheme`, `themeMode`.
- ويدجت `widgets/app_prefs_button.dart` (أيقونة بتفتح Bottom Sheet) فيها اختيار الثيم (حسب الجهاز / فاتح / داكن). **جزء اللغة هيتضاف في الخطوة 25.** حط الزرار في `profile_screen` دلوقتي، وفي شاشات الدخول في الخطوة 24.

### [ ] الخطوة 14: مراجعة ألوان الثيم - الرئيسية والبانرات والقراءات
**ارفع لي:** `screens/home_screen.dart`, `widgets/spike_banner.dart`, `widgets/tier_alert_banner.dart`, `widgets/add_reading_sheet.dart`, `screens/readings_history_screen.dart`, `core/theme/app_theme.dart`
- استبدل الألوان الثابتة (`Colors.teal.shade50`, `Colors.black54`, `Colors.amber.shade50`, `Colors.orange...`, `Colors.red`, `Colors.grey.shade200`...) بألوان من `Theme.of(context).colorScheme` أو من `AppColors`، بحيث كل حاجة تبان كويس في الداكن.
- متغيّرش في أي منطق أو نصوص.

### [ ] الخطوة 15: مراجعة ألوان الثيم - باقي الشاشات
**ارفع لي:** `screens/charts_and_budget_screen.dart`, `screens/appliances_screen.dart`, `screens/profile_screen.dart`, `screens/onboarding_screen.dart`, `screens/auth_screens.dart`, `widgets/voice_and_ocr_inputs.dart`, `core/theme/app_theme.dart`
- نفس الشغل زي الخطوة 14. ركّز في ألوان `fl_chart` (الأعمدة، الشبكة، النصوص على المحاور، الـ Pie) عشان تتقري في الداكن.
- لو الملف طويل (charts أو auth) قسّمه لنصّين حسب القاعدة 3.

---

## المرحلة هـ: اللغة (عربي / إنجليزي) بـ easy_localization

### [ ] الخطوة 16: تهيئة easy_localization
**ارفع لي:** `pubspec.yaml`, `main.dart`, `services/local_prefs.dart`, `core/router/app_router.dart`
- ضيف `easy_localization` و `flutter_localizations` (من sdk). ملفات `assets/translations/ar.json` و `assets/translations/en.json` وتتسجل في `pubspec.yaml`.
- المبدأ: **`saveLocale: false`** و `startLocale` من `LocalPrefs.localeCode` (null = لغة الجهاز). عشان `easy_localization` بتخزّن اللغة في `shared_preferences` افتراضيًا ونحن بنستخدم Hive. (ولو الباكدج لسه بتسحبها كاعتمادية داخلية فده طبيعي.)
- `supportedLocales`: `ar` و `en`. `fallbackLocale`: `ar` (لو لغة الجهاز مش مدعومة).
- لفّ `runApp` بـ `EasyLocalization` وضيف الـ `localizationDelegates` و `supportedLocales` و `locale` في `MaterialApp.router`. **امسح الـ `Directionality` الإجباري RTL**، لأن الاتجاه هيتظبط لوحده من اللغة.
- مفاتيح مبدئية: `app_name` (كيلو وات / Kilowatt) و `common.ok/cancel/save/delete/retry/...`. استخدم تسمية بنقط: `home.title`، `readings.empty`... وحافظ على اللهجة المصرية في `ar.json`.
- قول المستخدم: `flutter pub get` وإنه يعمل restart كامل (مش hot reload).
- **قاعدة لكل الخطوات من 17 لـ 24:** مع الكود، اكتب **بس المفاتيح الجديدة** للـ `ar.json` و `en.json` كـ JSON جاهز للّصق (متعيدش الملف كله). وخلّي الأرقام لاتينية. التواريخ بصيغة رقمية (`d/M`, `yyyy/MM/dd`) فمحتاجين نغيّر locale بس لو ظهرت أرقام هندية.

### [ ] الخطوة 17: ترجمة نصوص الموديلات والحسابات
**ارفع لي:** `models/app_models.dart`, `core/period_calculator.dart`
- نصوص `TariffBreakdown` (اسم الشريحة، التفاصيل، "مقابل خدمة العملاء")، ورسالة `TierAlert.message`، حوّلها لمفاتيح `tr(namedArgs: {...})`.
- متغيّرش في الحسابات أو الأرقام. راجع إن `nextTierName` و `tierName` متتبعتش كنص عربي ثابت لأي شاشة.

### [ ] الخطوة 18: ترجمة الـ Cubit والإشعارات ورسائل الأخطاء
**ارفع لي:** `cubit/electricity_cubit.dart`, `services/notification_service.dart`, `screens/auth_screens.dart`
- اقتراحات الأجهزة (`getSmartUsageSuggestions`)، ورسائل `updateRecord` (أخطاء المنطق)، ونصوص `NotificationService` (العناوين والرسائل وأسماء القنوات)، و `authErrorMessage` كلها بـ `tr()`.
- `tr()` من غير context شغّال بعد تهيئة easy_localization. الإشعارات المجدولة بتتعاد جدولتها لما اللغة تتغيّر (هنوصّلها في الخطوة 25).
- من `auth_screens` عدّل **الدالة `authErrorMessage` بس** هنا. باقي النصوص في الخطوة 24.

### [ ] الخطوة 19: ترجمة الرئيسية والبانرات
**ارفع لي:** `screens/home_screen.dart`, `widgets/spike_banner.dart`, `widgets/tier_alert_banner.dart`
- كل نصوص الشاشات دي بمفاتيح وترجمة إنجليزي.

### [ ] الخطوة 20: ترجمة إضافة وتعديل القراءات
**ارفع لي:** `widgets/add_reading_sheet.dart`, `screens/readings_history_screen.dart`

### [ ] الخطوة 21: ترجمة التحليلات
**ارفع لي:** `screens/charts_and_budget_screen.dart`
- ملف طويل: قسّمه لنصّين لو لزم (حسب القاعدة 3).

### [ ] الخطوة 22: ترجمة الأجهزة والـ Onboarding
**ارفع لي:** `screens/appliances_screen.dart`, `screens/onboarding_screen.dart`

### [ ] الخطوة 23: ترجمة حسابي وزراير التنقل ونصوص OCR/الصوت
**ارفع لي:** `screens/profile_screen.dart`, `core/router/app_router.dart`, `widgets/voice_and_ocr_inputs.dart`
- أسماء التابات في الـ NavigationBar، ونصوص حسابي ونافذة حذف الحساب، ونصوص رسائل الـ OCR والصوت (اللي اتجمّعت في دالة واحدة في الخطوة 3).
- متترجمش برومبت Gemini، يفضل عربي/إنجليزي ثابت.

### [ ] الخطوة 24: ترجمة شاشات الدخول + زرار الثيم/اللغة قبل تسجيل الدخول
**ارفع لي:** `screens/auth_screens.dart`, `widgets/app_prefs_button.dart`
- ملف طويل (حوالي 600 سطر): قسّمه لنصّين (أ: الدخول، ب: باقي الشاشات) حسب القاعدة 3.
- حط `AppPrefsButton` في كل شاشات الدخول/التسجيل/استعادة كلمة السر (في الـ AppBar أو أعلى الشاشة)، عشان اليوزر يغيّر الثيم واللغة قبل ما يسجّل دخول.

### [ ] الخطوة 25: اختيار اللغة + ربطها بالصوت والإشعارات
**ارفع لي:** `widgets/app_prefs_button.dart`, `services/local_prefs.dart`, `widgets/voice_and_ocr_inputs.dart`, `main.dart`, `core/spoken_number_parser.dart`
- ضيف في `AppPrefsButton` اختيار اللغة (حسب الجهاز / العربية / English). التغيير بـ `context.setLocale(...)` وبيتخزن في `LocalPrefs.localeCode` (الاختيار "حسب الجهاز" = مسح القيمة و `context.resetLocale()`).
- الصوت: `localeId` يتبع لغة التطبيق (`ar_EG` أو `en_US`، مع نفس منطق الاختيار من الخطوة 5). في الإنجليزي ضيف دعم الأرقام المكتوبة بالكلمات للـ parser ("two hundred and fifty").
- الإشعارات: لما اللغة تتغيّر اعمل `syncReminders` تاني (الـ BlocListener أو listener على `context.locale`).
- اختبار: غيّر اللغة والثيم من شاشة الدخول (من غير تسجيل)، اقفل التطبيق وافتحه واتأكد إنهم اتحفظوا، وإنه من غير اختيار بيمشي على لغة الجهاز.

---

## المرحلة و: الهوية (الاسم والأيقونة والـ Splash)

> **ملفات اللوجو:** اللي اتبعت عبارة عن صور JPG (فيها خلفية بيضا وأركان مدورة) وأيقونة ICO. مش مناسبين مباشرة للأيقونة. المستخدم لازم يجهّز (من أداة التصميم اللي عمل بيها اللوجو) الملفات دي في `assets/images/`:
> 1. `icon.png`: 1024×1024، **مربع كامل بدون أركان مدورة وبدون خلفية بيضا** (الخلفية التيل ممتدة لحد الحواف).
> 2. `icon_foreground.png`: 1024×1024 **شفاف**، الرمز بس (العداد + البرق + الفيشة)، محصور في وسط حوالي 60% من الصورة (للأيقونة المتكيّفة في أندرويد).
> 3. `logo.png`: الرمز بس بخلفية شفافة، حوالي 512 بكسل، للـ Splash.

### [ ] الخطوة 26: اسم الأبليكيشن وأيقونة التشغيل
**ارفع لي:** `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`
- الاسم: أندرويد `android:label="@string/app_name"` مع `res/values/strings.xml` (Kilowatt) و `res/values-ar/strings.xml` (كيلو وات). iOS: `CFBundleDisplayName` (و `InfoPlist.strings` لكل لغة لو عايز نفس الفكرة).
- غيّر `title` في `MaterialApp` لـ `'app_name'.tr()` (لو لسه متغيّرش).
- الأيقونة: ضيف `flutter_launcher_icons` (dev) وإعداداته في `pubspec.yaml`: `image_path: assets/images/icon.png`، `adaptive_icon_background: "#0A6B66"` (أو لون الخلفية الفعلي)، `adaptive_icon_foreground: assets/images/icon_foreground.png`، و `remove_alpha_ios: true`.
- الأمر: `dart run flutter_launcher_icons`. وقول المستخدم يمسح التطبيق من الجهاز ويثبّته من جديد عشان الأيقونة تتحدث.
- راجع إن اسم الـ `package`/`bundle id` مش هيتغيّر (مش مطلوب) وإن Firebase ما اتأثرش.

### [ ] الخطوة 27: Splash الأصلي (Native)
**ارفع لي:** `pubspec.yaml`
- ضيف `flutter_native_splash` (dev) وإعداداته: `color: "#0A6B66"` و `color_dark: "#0A4F50"` (أو قريب منهم)، `image: assets/images/logo.png`، وقسم `android_12` بنفس الألوان والصورة. بدون branding.
- الأمر: `dart run flutter_native_splash:create`.
- الهدف: متبقاش في وميض أبيض وقت فتح التطبيق، ويتسلّم لشاشة Splash الفلاتر من غير قفزة في اللون.

### [ ] الخطوة 28: شاشة Splash جوه التطبيق (Flutter)
**ارفع لي:** `core/router/app_router.dart`, `core/theme/app_theme.dart`, `main.dart`
- `screens/splash_screen.dart`: خلفية بنفس لون الـ native splash، اللوجو يظهر بـ fade + scale خفيف، واسم "كيلو وات" تحته (بـ `tr('app_name')`) وسطر مختصر اختياري. الأنيميشن حوالي ثانية ونص بحد أدنى.
- ده المسار `/splash` (الـ initial location). الـ Redirect من الخطوة 11 بيحوّل بعد ما يخلص التحميل (auth + `settingsLoaded`) **وبعد الحد الأدنى للأنيميشن**، من غير ما نأخر المستخدم أكتر من اللازم.
- لازم يبان كويس في الداكن والفاتح وفي RTL و LTR.
- لو في `Hive` أو `Firebase` initialization بطيئة، خليها تتم قبل `runApp` أو أثناء الـ splash مش بعده.

---

## المرحلة ز: مراجعة نهائية

### [ ] الخطوة 29: تنضيف ومراجعة
- شيل أي كود أو imports أو نصوص عربي ثابتة اتنسيت (`grep` على الحروف العربية جوه ملفات `lib/` ما عدا البرومبت).
- راجع إن كل `Colors.xxx` المتبقية مقصودة.
- اطلب من المستخدم يجرّب السيناريو: أول تشغيل (Splash) ← الدخول وتغيير اللغة والثيم قبل التسجيل ← Onboarding ← قراءة بالصوت وبالـ OCR (إضافة وتعديل) ← تعديل/حذف قراءة ← تبديل اللغة والثيم من حسابي ← إشعارات ← تسجيل خروج ← دخول بحساب تاني (والتأكد إن مفيش بيانات اتخلطت من الكاش) ← حذف حساب.
- ذكّر المستخدم: **يعمل Revoke لمفتاح Gemini الحالي** لو لسه معملش، ويراجع أسعار الشرائح مع التعريفة الرسمية، ويراجع Firestore Rules.

---

## سجل التقدم
(كلود يضيف هنا سطر بعد كل خطوة)
- الخطوة 1: كانت متنفّذة فعلًا في `main.dart` اللي المستخدم رفعه: `GestureDetector(behavior: HitTestBehavior.translucent, onTap: unfocus)` لافّ الـ child جوه `Directionality` في `MaterialApp.builder` (والـ child هو الـ Navigator فبيغطي الـ Dialogs والـ Bottom Sheets). اتعلّمت `[x]` من غير تعديل.
- الخطوة 2: في `screens/readings_history_screen.dart` اتشال `enableOcr: false` من `SmartInputSuffixButtons` في `_EditReadingDialog`، فزرار الـ OCR بقى ظاهر جنب الصوت في تعديل القراءة. راجعت كل الأماكن: إضافة قراءة (`add_reading_sheet.dart`) وتعديل قراءة الاتنين ظاهرين. الـ Onboarding الاتنين ظاهرين في أول مرة، وفي وضع التعديل لو في قراءات مسجّلة الحقل نفسه مقفول (من الخطوة 14 في الخطة الأولى) فالزراير مخفية قصدًا.
- الخطوة 3: `widgets/voice_and_ocr_inputs.dart`: كل رسائل الـ OCR والصوت (مفيش أرقام، مفيش نت، timeout، مشكلة مفتاح/سيرفر، خدمة الصوت مش متاحة، فشل فتح الكاميرا) بقت في `AlertDialog` بـ `useRootNavigator: true` عبر دالة واحدة `_showMessageDialog` (بتاخد title وmessage وقايمة actions)، وكل النصوص مجمّعة في كلاس `_Msg` عشان تتحوّل لـ `tr()` في الخطوة 23. وقت الـ OCR بيظهر Dialog تحميل "جاري قراءة العداد..." فيه زرار إلغاء (بيلغي الطلب بـ `CancelToken`) واتقفل في `finally`. لو الطلب عدّى 20 ثانية (أو timeout من الشبكة) بيظهر "الأمر أخد وقت" بخيارين: حاول تاني / هكتب الرقم بنفسي. أخطاء الـ OCR فيها زرار "حاول تاني" (إلا مشكلة المفتاح)، و"مفيش أرقام" فيها "صوّر تاني". `services/gemini_ocr_service.dart`: اتضاف `OcrErrorType` و`OcrException` (بتتفرّق بين مفتاح ناقص / timeout / مفيش نت / خطأ سيرفر بكوده / إلغاء)، و`extractMeterNumbers(file, {cancelToken})`، وتفاصيل الأخطاء التقنية بتتطبع في الـ debug log بس ومبتتعرضش للمستخدم. الـ spinner الصغير اللي كان في مكان زرار الـ OCR اتشال (الـ Dialog مكانه). الصوت ماتغيّرش غير في الرسالة (الخطوة 5 و6 هيشتغلوا عليه).
- الخطوة 4: `services/gemini_ocr_service.dart`: الموديل بقى `gemini-3.5-flash-lite` (افتراضيه تفكير MINIMAL)، و`thinkingConfig.thinkingLevel = 'minimal'` (متتبعتش معاه thinkingBudget)، و`mediaResolution = MEDIA_RESOLUTION_MEDIUM` (ثابت يتغيّر لـ LOW لو لسه بطيء)، و`maxOutputTokens = 128`، وشيلت `temperature` (Flash-Lite بيتجاهلها)، وحطيت `maxItems: 4` للـ readings. البرومبت اتقصّر. التايم أوت: connect 8 / send 12 / receive 15 ثانية (والـ 20 ثانية الكلية في الواجهة زي ما هي). في الـ debug log بيطبع الوقت بالمللي ثانية وحجم الصورة وعدد التوكنز لكل طلب. اتضاف `OcrErrorType.badKey` (Gemini بيرجّع 400 لما المفتاح غلط فبنفرّقه من النص). `widgets/voice_and_ocr_inputs.dart`: `pickImage` بقى `maxWidth/maxHeight = 1024` و`imageQuality = 70` (ثوابت `_ocrMaxSide` و`_ocrJpegQuality` في أول الـ State). لو الموديل رجّع 404 في الـ log، ارجع لـ `gemini-3.5-flash` في `_model`.
  (تصحيح من المستخدم على الخطوة 4: `pickImage` بياخد `maxWidth/maxHeight` كـ `double` فاتضاف `.toDouble()` على `_ocrMaxSide`.)
- الخطوة 5: **السبب:** `AndroidManifest.xml` كان ناقصه `RECORD_AUDIO` و`INTERNET` وعنصر `<queries>` لـ `android.speech.RecognitionService` (من Android 11 من غيره `initialize()` بترجّع false على طول وده كان العرض بالظبط). اتضافوا. `Info.plist` اتضاف فيه `NSMicrophoneUsageDescription` و`NSSpeechRecognitionUsageDescription` (وكمان `NSCameraUsageDescription` و`NSPhotoLibraryUsageDescription` عشان الـ OCR على iOS). `widgets/voice_and_ocr_inputs.dart`: جلسة الصوت بقت في Dialog "بسمعك..." (`_VoiceListeningDialog`) فيه النص المسموع لحظيًا وزراير إلغاء/إيقاف، وبيتقفل لوحده لما الكلام يخلص، والنتيجة بتتحط في الحقل بعد ما تبقى نهائية بس. الـ locale: `ar_EG` ثم أي `ar_*` ثم لغة الجهاز (مع ملحوظة في النافذة لو رجعنا للغة الجهاز). `initialize` بترجّع false فبنفرّق بين "الإذن مرفوض" و"مفيش خدمة صوت على الجهاز" بـ `hasPermission`. أخطاء المحرّك (`error_no_match`, `error_network`, `error_language_not_supported`...) بتتحوّل لرسايل واضحة وبتتطبع في الـ debug log. `SpeechToText` singleton فبنبعتله callbacks ثابتة (`_SpeechHub`) بتحوّل للنافذة الحالية. استخدمنا `listenOptions: SpeechListenOptions(partialResults, cancelOnError)` و`listenFor: 20s` و`pauseFor: 3s`. تحويل الكلمات لأرقام لسه بالطريقة القديمة (ارقام بس) والخطوة 6 هتعمل الـ parser.# خطة 2: تطوير تطبيق "كيلو وات"

> **تعليمات لكلود (اقرأها الأول):**
> 1. اقرأ الملف ده كله. وبعدين شوف في خطوتك قسم **"ارفع لي"**: لو الملفات دي مش مرفوعة قدامك في الشات، اطلبها من المستخدم **قبل ما تكتب أي كود** (متفترضش شكلها).
> 2. نفّذ **أول خطوة مش متعلّمة `[x]`** بس، ومتعملش خطوتين مع بعض.
> 3. اكتب الكود كامل للملفات اللي اتغيّرت (مش snippets) عشان المستخدم ينسخ ويلزق. **استثناء:** لو الملف أطول من حوالي 300 سطر والتعديل عليه كتير، قسّم الخطوة لنصّين (أ / ب) في الخطة نفسها، وخلّص النص الأول بس.
> 4. لو الخطوة محتاجة أمر في الترمنال (`flutter pub add`, `build_runner`...) أو تعديل في ملفات النظام (AndroidManifest, Info.plist, build.gradle) اكتب الأمر أو السطر بالظبط وقول المستخدم يحطه فين.
> 5. لو هتستخدم باكدج أو API ممكن يكون اتغيّر (أسماء موديلات Gemini، إصدارات الباكدجات، شكل الـ API)، دوّر في الدوكيومنتيشن الأول بدل ما تعتمد على الذاكرة.
> 6. بعد ما تخلص: علّم الخطوة `[x]` واكتب سطر قصير تحت "سجل التقدم" فيه إيه اللي اتغيّر والملفات الجديدة، وإيه اللي المستخدم لازم يعمله يدوي.
> 7. وقّف واستنى المستخدم يقولك كمّل.
> 8. متضيفش مكتبة state management تانية. كمّل بـ Cubit.

---

## معلومات ثابتة عن المشروع (متغيّرش فيها)

- اسم الأبليكيشن الجديد: **كيلو وات** (بالإنجليزي مقترح "Kilowatt"). كان اسمه "حاسبة الكهرباء".
- Flutter + **Cubit** (`flutter_bloc`) + Firebase Auth + Cloud Firestore. التصميم Material 3، لون أساسي teal.
- ألوان اللوجو: تيل غامق `#0A5455` إلى `#068679`، تيل فاتح للتفاصيل، وبرتقالي `#F9820C` / `#FBA41F` كلون تنبيه.
- الحساب **دايمًا بنظام الشرائح** (`ElectricityTariffCalculator`). مفيش اختيار نوع عداد.
- Firestore: `users/{uid}` (email, createdAt, monthlyBudget, settings) و `users/{uid}/readings/{id}` و `users/{uid}/appliances/{id}`.
- الإعدادات اللي على مستوى الجهاز (الثيم واللغة) **مش بتتخزن في Firestore**. بتتخزن محلياً في Hive، عشان تشتغل قبل تسجيل الدخول.
- النصوص الحالية كلها عربي مصري ومكتوبة جوه الكود. هتتنقل لملفات ترجمة في الخطوات 16 - 24.
- الأرقام والتواريخ تفضل **بأرقام لاتينية (0-9)** في اللغتين.

## الملفات الحالية (بعد الخطة الأولى)

- `main.dart` (فيه `AuthGate` و `MainNavigationScreen` و BlocListener للإشعارات)
- `cubit/electricity_cubit.dart`
- `models/app_models.dart` (`MeterRecord`, `ApplianceItem`, `UserSettings`, `TariffBreakdown`, `ElectricityTariffCalculator`)
- `core/period_calculator.dart`
- `core/constants/api_keys.dart` (في .gitignore)
- `services/gemini_ocr_service.dart`, `services/notification_service.dart`
- `widgets/voice_and_ocr_inputs.dart` (`SmartInputSuffixButtons`, `InputAssistUtils`), `widgets/add_reading_sheet.dart`, `widgets/spike_banner.dart`, `widgets/tier_alert_banner.dart`
- `screens/`: `auth_screens`, `onboarding_screen`, `home_screen`, `readings_history_screen`, `charts_and_budget_screen`, `appliances_screen`, `profile_screen`

## اللي اتعمل في الخطة الأولى (plan.md) - كله خلص

- [x] 0: نقل مفتاح Gemini لملف خارج الـ git
- [x] 1 - 2: `UserSettings` وتخزينها في الـ Cubit
- [x] 3: شاشة الإعدادات الأولية (Onboarding)
- [x] 4 - 5: حسابات الدورة والشاشة الرئيسية
- [x] 6 - 8: إضافة قراءة بالقراءة الحالية بس، التصفير/تغيير العداد، سجل القراءات (تعديل وحذف)
- [x] 9 - 11: مقارنة الدورات، توزيع الاستهلاك اليومي، الميزانية على التوقع
- [x] 12 - 13: اكتشاف القفزات وتنبيه الشريحة جوه الأبليكيشن
- [x] 14: إعدادات الحساب من شاشة حسابي
- [x] 15: الإشعارات المحلية (تذكير + تنبيه شريحة)
- [x] 16: تنضيف ومراجعة نهائية

---

## المرحلة أ: إصلاحات الإدخال (OCR + الصوت + الكيبورد)

### [x] الخطوة 1: إلغاء التركيز لما اليوزر يضغط برّه الـ TextField
**ارفع لي:** `main.dart`
- في `MaterialApp.builder` لُفّ الـ child بـ `Listener` أو `GestureDetector(behavior: HitTestBehavior.translucent)` بيعمل `FocusManager.instance.primaryFocus?.unfocus()` لما اليوزر يضغط على أي مكان فاضي.
- لازم يشتغل جوه الـ Dialogs والـ Bottom Sheets كمان (دي بتتفتح جوه الـ Navigator اللي تحت الـ builder فالمفروض تتغطى). اتأكد من ده.
- متكسرش الضغط على الأزرار أو الـ scroll. لو الـ GestureDetector بيعمل مشكلة استخدم `Listener(onPointerDown)`.
- هتتنقل نفس الفكرة لـ `MaterialApp.router` في الخطوة 12.

### [x] الخطوة 2: زرار OCR في نافذة تعديل القراءة
**ارفع لي:** `screens/readings_history_screen.dart`, `widgets/voice_and_ocr_inputs.dart`
- في `_EditReadingDialog` الـ `SmartInputSuffixButtons` متعمله `enableOcr: false`. شيل ده عشان الـ OCR يشتغل.
- راجع كل أماكن استخدام `SmartInputSuffixButtons` (Onboarding، إضافة قراءة، تعديل قراءة) وتأكد إن الاتنين (صوت و OCR) ظاهرين في الكل.

### [x] الخطوة 3: رسائل الخطأ تظهر فوق الـ Bottom Sheet
**ارفع لي:** `widgets/voice_and_ocr_inputs.dart`
- المشكلة: الـ SnackBar بيظهر ورا الـ Bottom Sheet فاليوزر مبيشوفوش.
- الحل: كل رسائل الـ OCR والصوت (مفيش أرقام، خطأ في الاتصال، timeout، الخدمة مش متاحة) تتعرض في `AlertDialog` صغير (`showDialog` بـ `useRootNavigator: true`) فيه رسالة واضحة وزر "تمام"، ولو الخطأ OCR زر "حاول تاني".
- وقت الـ OCR نفسه اعرض Dialog تحميل مودال فيه "جاري قراءة العداد..." وزر "إلغاء" (يلغي الطلب بـ `CancelToken` من Dio). اقفله في `finally`.
- لو الطلب عدّى 20 ثانية اعرض رسالة "الأمر أخد وقت" مع خيارين: حاول تاني / اكتب الرقم بنفسك.
- اجعل الرسائل في دالة واحدة (مثلاً `_showMessageDialog`) عشان تتحوّل لـ `tr()` بسهولة في الخطوة 23.

### [x] الخطوة 4: تسريع الـ OCR
**ارفع لي:** `services/gemini_ocr_service.dart`, `widgets/voice_and_ocr_inputs.dart`
- السبب الأرجح للبطء: صورة كبيرة، والموديل بيعمل "تفكير" (thinking) قبل الرد، وبرومبت طويل.
- قلّل حجم الصورة قبل الإرسال (مثلاً `maxWidth` حوالي 1024 و `imageQuality` حوالي 70 في `pickImage`، أو ضغط إضافي بـ `flutter_image_compress` لو لازم). متقلّلش لدرجة تخلي الأرقام مش مقروءة.
- في `generationConfig` عطّل أو قلّل الـ thinking (اسم الباراميتر بيختلف حسب الموديل: `thinkingConfig`... **دوّر في دوكيومنتيشن Gemini للموديل المستخدم**)، وحط `maxOutputTokens` صغير (حوالي 64)، و `mediaResolution` منخفض لو متاح.
- اختصر البرومبت (جملة أو اتنين). جرّب موديل أخف (flash-lite أو الأحدث المتاح) لو ده بيسرّع من غير ما يضعف الدقة.
- قصّر الـ timeouts (connect/receive) وخلّي رسالة الـ timeout واضحة (مربوطة بالخطوة 3).
- اكتب للمستخدم الوقت التقريبي قبل/بعد، ولو عايزه يقيس هو: يطبع `Stopwatch` في الـ debug log.

### [x] الخطوة 5: الميكروفون - الأذونات والتشخيص
**ارفع لي:** `widgets/voice_and_ocr_inputs.dart`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist` (لو بيشتغل على iOS)
- الميكروفون حاليًا مش شغال خالص. أسباب محتملة لازم تتعالج:
  - **Android:** `RECORD_AUDIO` و `INTERNET` في الـ Manifest، وعنصر `<queries>` فيه `android.speech.RecognitionService` (لازم من Android 11).
  - **iOS:** `NSMicrophoneUsageDescription` و `NSSpeechRecognitionUsageDescription` في `Info.plist`.
  - الـ locale `ar_EG` ممكن يكون مش موجود على الجهاز. استخدم `_speech.locales()` واختار `ar_EG`، وإلا أي `ar_*`، وإلا لغة الجهاز.
  - `initialize()` بترجّع false لو الإذن اترفض أو مفيش خدمة تعرّف صوت (مثلاً مفيش Google app أو المحاكي). وضّح السبب للمستخدم بدل الرسالة العامة.
- حط `onError` يعرض سبب الخطأ فعلاً (في الـ debug log وللمستخدم بدرجة مناسبة).
- اعرض حالة الاستماع بوضوح: Dialog فيه "بسمعك... قول القراءة" والنص المسموع لحظيًا وزر "إيقاف"، يتقفل لوحده لما الكلام يخلص.
- متحطش النتيجة في الحقل إلا لما تبقى نتيجة نهائية (أو آخر نتيجة جزئية وقت الإيقاف)، واليوزر يقدر يعدّل الرقم بعدها.
- استخدم `listenFor` و `pauseFor` مناسبين، وراجع الـ API في إصدار `speech_to_text` المثبّت في `pubspec.yaml`.
- اكتب للمستخدم قايمة اختبار: على جهاز حقيقي، إذن الميكروفون، وهل Google speech service شغال.

### [x] الخطوة 6: الميكروفون - تحويل الكلام لرقم
**ارفع لي:** `widgets/voice_and_ocr_inputs.dart`
- `InputAssistUtils.extractNumericValue` بتفهم أرقام بس. لكن محرّك الصوت العربي غالبًا بيرجّع كلمات ("ألف وميتين وخمسين").
- اعمل ملف جديد `core/spoken_number_parser.dart` فيه دالة نقية `String? parseSpokenNumber(String text)` تفهم:
  - أرقام لاتينية وعربية-هندية (٠-٩) لو المحرّك رجّعها.
  - رقم رقم: "اتنين تلاتة خمسة أربعة" ← 2354 (لو كل الكلمات آحاد أو صفر).
  - أعداد مركبة بالعامية المصرية والفصحى: واحد/اتنين/تلاتة/أربعة/خمسة/ستة/سبعة/تمانية/تسعة/عشرة/حداشر/اتناشر.../عشرين...تسعين/ميه/مية/ميتين/تلتمية.../ألف/ألفين/تلات تلاف... مع "و" العطف.
  - الكسور: "فاصلة" أو "نقطة" ثم أرقام ← 3254.5.
  - "صفر" و "زيرو".
- لو مفهمش حاجة يرجّع null ويعرض Dialog "مفهمتش الرقم، جرّب تقول الأرقام واحد واحد".
- اكتب `test/spoken_number_parser_test.dart` فيه حالات كتير، وقول المستخدم يشغّل `flutter test`.
- (في الخطوة 25 هنضيف دعم الإنجليزي لما اللغة تتغيّر.)

---

## المرحلة ب: التخزين المحلي بـ Hive

> **قرار تصميم:** حاليًا `shared_preferences` مستخدمة بس في نقل البيانات القديمة (legacy migration) جوه الـ Cubit. هنستخدم Hive لحاجتين: (1) إعدادات الجهاز (ثيم ولغة)، (2) كاش محلي للقراءات والأجهزة والإعدادات بحيث التطبيق يفتح بسرعة. Firestore بيفضل مصدر الحقيقة. بنشيل `shared_preferences` من المشروع في الخطوة 10، بس تنبّه إن `easy_localization` بتحتاجها داخليًا (انظر الخطوة 16).

### [ ] الخطوة 7: إضافة Hive وتهيئته + صندوق إعدادات الجهاز
**ارفع لي:** `pubspec.yaml`, `main.dart`
- ضيف `hive` و `hive_flutter` (و `hive_generator` و `build_runner` في dev). **دوّر الأول على pub.dev**: لو `hive_generator` القديم بيتعارض مع إصدارات `analyzer` / `build_runner` الحالية، استخدم **`hive_ce` + `hive_ce_flutter` + `hive_ce_generator`** (نفس الـ API تقريبًا)، وقول المستخدم ليه.
- ملف جديد `services/local_prefs.dart`: كلاس `LocalPrefs` (singleton) بيفتح box اسمه `prefs` فيه `themeMode` (نص: system / light / dark) و `localeCode` (نص أو null = لغة الجهاز). فيه `init()` و getters/setters.
- في `main()`: `await Hive.initFlutter()` ثم `await LocalPrefs.instance.init()` قبل `runApp`.

### [ ] الخطوة 8: Hive Adapters بالـ Generator
**ارفع لي:** `models/app_models.dart`, `pubspec.yaml`
- ضيف `part 'app_models.g.dart';` وعلّم `MeterRecord` (typeId 0) و `ApplianceItem` (typeId 1) و `UserSettings` (typeId 2) بـ `@HiveType` و `@HiveField(n)` لكل حقل. **أرقام الـ HiveField متتغيّرش بعد كده أبدًا** (اكتب ده في تعليق).
- متمسّش `toMap/fromMap` (لسه محتاجينهم لـ Firestore). متغيّرش في منطق الحساب (`ElectricityTariffCalculator`).
- قول المستخدم الخطوات بالترتيب:
  1. `flutter pub get`
  2. `dart run build_runner build --delete-conflicting-outputs`
  3. لو ظهر خطأ، يبعتهولك.
- سجّل الـ adapters في `LocalPrefs.init()` أو دالة تهيئة مركزية (`registerAdapter` مرة واحدة).

### [ ] الخطوة 9: كاش Hive جوه الـ Cubit
**ارفع لي:** `cubit/electricity_cubit.dart`, `services/local_prefs.dart`, `models/app_models.dart`
- لكل مستخدم افتح boxes باسم يحتوي الـ uid (مثلاً `readings_<uid>`, `appliances_<uid>`, `user_<uid>` للميزانية والإعدادات).
- عند تسجيل الدخول: ابعت الحالة المخزنة فورًا (لو موجودة، ومعاها `settingsLoaded = true`) عشان الشاشة الرئيسية تظهر من غير spinner. بعدها استمع لـ Firestore واكتب كل تحديث في الـ box.
- عند تسجيل الخروج: اقفل الـ boxes. عند حذف الحساب (`deleteAllUserData`): امسح الـ boxes من القرص `deleteBoxFromDisk`.
- متخليش بيانات مستخدم تظهر لمستخدم تاني أبدًا.
- لو الكود هيطلع كبير، اعمل ملف مساعد `services/local_cache.dart` (كلاس `LocalCache` بيدير الـ boxes) والـ Cubit يستخدمه.

### [ ] الخطوة 10: إزالة shared_preferences
**ارفع لي:** `cubit/electricity_cubit.dart`, `pubspec.yaml`
- امسح `_migrateLocalDataIfAny` وثوابت `_budgetKey` وأخواتها واستيراد `shared_preferences`.
- **اسأل المستخدم الأول:** هل في أي جهاز لسه عليه بيانات قديمة محلية لسه ماتنقلتش لـ Firestore؟ لو آه، نأجّل الحذف.
- امسح الباكدج من `pubspec.yaml` (`flutter pub remove shared_preferences`).

---

## المرحلة ج: التنقل بـ go_router

### [ ] الخطوة 11: ملف الـ Router والـ Redirect
**ارفع لي:** `main.dart`, `screens/auth_screens.dart`, `cubit/electricity_cubit.dart`, `pubspec.yaml`
- ضيف `go_router`. اعمل `core/router/app_router.dart` فيه أسماء المسارات كثوابت: `/splash`, `/login` (والتسجيل واستعادة كلمة السر حسب اللي موجود فعلًا في `auth_screens`), `/onboarding`, `/home`, `/readings`, `/analytics`, `/appliances`, `/profile`, `/profile/settings`.
- `/home` وأخواتها الأربعة في `StatefulShellRoute.indexedStack` (الشاشة بتحتفظ بحالتها)، والـ `NavigationBar` الحالي يتنقل لـ `ShellRoute` builder.
- الـ `redirect`: مش مسجّل دخول ← شاشات الـ auth بس. مسجّل ولسه `settingsLoaded == false` ← `/splash`. مسجّل و `onboardingDone == false` ← `/onboarding`. غير كده، لو في صفحة auth أو splash أو onboarding ← `/home`.
- `refreshListenable`: ChangeNotifier بيسمع لـ `authStateChanges` وللـ Cubit stream (`settingsLoaded`, `onboardingDone`). الـ `GoRouter` يتبني **مرة واحدة** (مش جوه `build`).
- مفيش تغيير على main.dart لسه. بس الملف الجديد، وقول للمستخدم إنه مش شغّال لحد الخطوة 12.

### [ ] الخطوة 12: توصيل الـ Router بالتطبيق وتحويل التنقل
**ارفع لي:** `main.dart`, `core/router/app_router.dart`, `screens/profile_screen.dart`, `screens/auth_screens.dart`, `screens/onboarding_screen.dart`
- حوّل `MaterialApp` لـ `MaterialApp.router` وامسح `AuthGate` و `MainNavigationScreen`. خلّي `BlocProvider` و `BlocListener` الإشعارات فوقه زي ما هم.
- حط تاني غلاف الـ unfocus من الخطوة 1 في `builder`. وسيب `Directionality` الإجباري (هيتشال في الخطوة 16).
- حوّل كل `Navigator.push/pushReplacement/pop` اللي بينقل بين **صفحات** لـ `context.push/go/pop`. اللي بيقفل `Dialog` أو `BottomSheet` يفضل `Navigator.pop`.
- زرار "إضافة قراءة" في الرئيسية لسه بيفتح `showAddReadingSheet`.
- اختبار: فتح التطبيق مسجّل/مش مسجّل، Onboarding، تغيير تاب والرجوع بزرار الباك، تسجيل خروج، حذف حساب.

---

## المرحلة د: الثيم (داكن / فاتح / حسب الجهاز)

### [ ] الخطوة 13: ثيم فاتح وداكن + ThemeCubit + زرار الاختيار
**ارفع لي:** `main.dart`, `services/local_prefs.dart`, `screens/profile_screen.dart`
- ملف `core/theme/app_theme.dart`: `lightTheme` و `darkTheme` من `ColorScheme.fromSeed` بنفس الـ seed (تيل `#0A7A6E` مقترح) و `brightness`، Material 3. ولون برتقالي من اللوجو كـ tertiary للتنبيهات.
- `ThemeExtension` اسمه `AppColors` فيه ألوان التنبيهات (warning/spike/tier: خلفية وحدود ونص) وألوان النجاح والخطر، بنسختين فاتحة وداكنة.
- `cubit/theme_cubit.dart` (`ThemeMode`) بيقرأ ويكتب في `LocalPrefs`. الافتراضي `ThemeMode.system`. ويتربط في `MaterialApp.router`: `theme`, `darkTheme`, `themeMode`.
- ويدجت `widgets/app_prefs_button.dart` (أيقونة بتفتح Bottom Sheet) فيها اختيار الثيم (حسب الجهاز / فاتح / داكن). **جزء اللغة هيتضاف في الخطوة 25.** حط الزرار في `profile_screen` دلوقتي، وفي شاشات الدخول في الخطوة 24.

### [ ] الخطوة 14: مراجعة ألوان الثيم - الرئيسية والبانرات والقراءات
**ارفع لي:** `screens/home_screen.dart`, `widgets/spike_banner.dart`, `widgets/tier_alert_banner.dart`, `widgets/add_reading_sheet.dart`, `screens/readings_history_screen.dart`, `core/theme/app_theme.dart`
- استبدل الألوان الثابتة (`Colors.teal.shade50`, `Colors.black54`, `Colors.amber.shade50`, `Colors.orange...`, `Colors.red`, `Colors.grey.shade200`...) بألوان من `Theme.of(context).colorScheme` أو من `AppColors`، بحيث كل حاجة تبان كويس في الداكن.
- متغيّرش في أي منطق أو نصوص.

### [ ] الخطوة 15: مراجعة ألوان الثيم - باقي الشاشات
**ارفع لي:** `screens/charts_and_budget_screen.dart`, `screens/appliances_screen.dart`, `screens/profile_screen.dart`, `screens/onboarding_screen.dart`, `screens/auth_screens.dart`, `widgets/voice_and_ocr_inputs.dart`, `core/theme/app_theme.dart`
- نفس الشغل زي الخطوة 14. ركّز في ألوان `fl_chart` (الأعمدة، الشبكة، النصوص على المحاور، الـ Pie) عشان تتقري في الداكن.
- لو الملف طويل (charts أو auth) قسّمه لنصّين حسب القاعدة 3.

---

## المرحلة هـ: اللغة (عربي / إنجليزي) بـ easy_localization

### [ ] الخطوة 16: تهيئة easy_localization
**ارفع لي:** `pubspec.yaml`, `main.dart`, `services/local_prefs.dart`, `core/router/app_router.dart`
- ضيف `easy_localization` و `flutter_localizations` (من sdk). ملفات `assets/translations/ar.json` و `assets/translations/en.json` وتتسجل في `pubspec.yaml`.
- المبدأ: **`saveLocale: false`** و `startLocale` من `LocalPrefs.localeCode` (null = لغة الجهاز). عشان `easy_localization` بتخزّن اللغة في `shared_preferences` افتراضيًا ونحن بنستخدم Hive. (ولو الباكدج لسه بتسحبها كاعتمادية داخلية فده طبيعي.)
- `supportedLocales`: `ar` و `en`. `fallbackLocale`: `ar` (لو لغة الجهاز مش مدعومة).
- لفّ `runApp` بـ `EasyLocalization` وضيف الـ `localizationDelegates` و `supportedLocales` و `locale` في `MaterialApp.router`. **امسح الـ `Directionality` الإجباري RTL**، لأن الاتجاه هيتظبط لوحده من اللغة.
- مفاتيح مبدئية: `app_name` (كيلو وات / Kilowatt) و `common.ok/cancel/save/delete/retry/...`. استخدم تسمية بنقط: `home.title`، `readings.empty`... وحافظ على اللهجة المصرية في `ar.json`.
- قول المستخدم: `flutter pub get` وإنه يعمل restart كامل (مش hot reload).
- **قاعدة لكل الخطوات من 17 لـ 24:** مع الكود، اكتب **بس المفاتيح الجديدة** للـ `ar.json` و `en.json` كـ JSON جاهز للّصق (متعيدش الملف كله). وخلّي الأرقام لاتينية. التواريخ بصيغة رقمية (`d/M`, `yyyy/MM/dd`) فمحتاجين نغيّر locale بس لو ظهرت أرقام هندية.

### [ ] الخطوة 17: ترجمة نصوص الموديلات والحسابات
**ارفع لي:** `models/app_models.dart`, `core/period_calculator.dart`
- نصوص `TariffBreakdown` (اسم الشريحة، التفاصيل، "مقابل خدمة العملاء")، ورسالة `TierAlert.message`، حوّلها لمفاتيح `tr(namedArgs: {...})`.
- متغيّرش في الحسابات أو الأرقام. راجع إن `nextTierName` و `tierName` متتبعتش كنص عربي ثابت لأي شاشة.

### [ ] الخطوة 18: ترجمة الـ Cubit والإشعارات ورسائل الأخطاء
**ارفع لي:** `cubit/electricity_cubit.dart`, `services/notification_service.dart`, `screens/auth_screens.dart`
- اقتراحات الأجهزة (`getSmartUsageSuggestions`)، ورسائل `updateRecord` (أخطاء المنطق)، ونصوص `NotificationService` (العناوين والرسائل وأسماء القنوات)، و `authErrorMessage` كلها بـ `tr()`.
- `tr()` من غير context شغّال بعد تهيئة easy_localization. الإشعارات المجدولة بتتعاد جدولتها لما اللغة تتغيّر (هنوصّلها في الخطوة 25).
- من `auth_screens` عدّل **الدالة `authErrorMessage` بس** هنا. باقي النصوص في الخطوة 24.

### [ ] الخطوة 19: ترجمة الرئيسية والبانرات
**ارفع لي:** `screens/home_screen.dart`, `widgets/spike_banner.dart`, `widgets/tier_alert_banner.dart`
- كل نصوص الشاشات دي بمفاتيح وترجمة إنجليزي.

### [ ] الخطوة 20: ترجمة إضافة وتعديل القراءات
**ارفع لي:** `widgets/add_reading_sheet.dart`, `screens/readings_history_screen.dart`

### [ ] الخطوة 21: ترجمة التحليلات
**ارفع لي:** `screens/charts_and_budget_screen.dart`
- ملف طويل: قسّمه لنصّين لو لزم (حسب القاعدة 3).

### [ ] الخطوة 22: ترجمة الأجهزة والـ Onboarding
**ارفع لي:** `screens/appliances_screen.dart`, `screens/onboarding_screen.dart`

### [ ] الخطوة 23: ترجمة حسابي وزراير التنقل ونصوص OCR/الصوت
**ارفع لي:** `screens/profile_screen.dart`, `core/router/app_router.dart`, `widgets/voice_and_ocr_inputs.dart`
- أسماء التابات في الـ NavigationBar، ونصوص حسابي ونافذة حذف الحساب، ونصوص رسائل الـ OCR والصوت (اللي اتجمّعت في دالة واحدة في الخطوة 3).
- متترجمش برومبت Gemini، يفضل عربي/إنجليزي ثابت.

### [ ] الخطوة 24: ترجمة شاشات الدخول + زرار الثيم/اللغة قبل تسجيل الدخول
**ارفع لي:** `screens/auth_screens.dart`, `widgets/app_prefs_button.dart`
- ملف طويل (حوالي 600 سطر): قسّمه لنصّين (أ: الدخول، ب: باقي الشاشات) حسب القاعدة 3.
- حط `AppPrefsButton` في كل شاشات الدخول/التسجيل/استعادة كلمة السر (في الـ AppBar أو أعلى الشاشة)، عشان اليوزر يغيّر الثيم واللغة قبل ما يسجّل دخول.

### [ ] الخطوة 25: اختيار اللغة + ربطها بالصوت والإشعارات
**ارفع لي:** `widgets/app_prefs_button.dart`, `services/local_prefs.dart`, `widgets/voice_and_ocr_inputs.dart`, `main.dart`, `core/spoken_number_parser.dart`
- ضيف في `AppPrefsButton` اختيار اللغة (حسب الجهاز / العربية / English). التغيير بـ `context.setLocale(...)` وبيتخزن في `LocalPrefs.localeCode` (الاختيار "حسب الجهاز" = مسح القيمة و `context.resetLocale()`).
- الصوت: `localeId` يتبع لغة التطبيق (`ar_EG` أو `en_US`، مع نفس منطق الاختيار من الخطوة 5). في الإنجليزي ضيف دعم الأرقام المكتوبة بالكلمات للـ parser ("two hundred and fifty").
- الإشعارات: لما اللغة تتغيّر اعمل `syncReminders` تاني (الـ BlocListener أو listener على `context.locale`).
- اختبار: غيّر اللغة والثيم من شاشة الدخول (من غير تسجيل)، اقفل التطبيق وافتحه واتأكد إنهم اتحفظوا، وإنه من غير اختيار بيمشي على لغة الجهاز.

---

## المرحلة و: الهوية (الاسم والأيقونة والـ Splash)

> **ملفات اللوجو:** اللي اتبعت عبارة عن صور JPG (فيها خلفية بيضا وأركان مدورة) وأيقونة ICO. مش مناسبين مباشرة للأيقونة. المستخدم لازم يجهّز (من أداة التصميم اللي عمل بيها اللوجو) الملفات دي في `assets/images/`:
> 1. `icon.png`: 1024×1024، **مربع كامل بدون أركان مدورة وبدون خلفية بيضا** (الخلفية التيل ممتدة لحد الحواف).
> 2. `icon_foreground.png`: 1024×1024 **شفاف**، الرمز بس (العداد + البرق + الفيشة)، محصور في وسط حوالي 60% من الصورة (للأيقونة المتكيّفة في أندرويد).
> 3. `logo.png`: الرمز بس بخلفية شفافة، حوالي 512 بكسل، للـ Splash.

### [ ] الخطوة 26: اسم الأبليكيشن وأيقونة التشغيل
**ارفع لي:** `pubspec.yaml`, `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist`
- الاسم: أندرويد `android:label="@string/app_name"` مع `res/values/strings.xml` (Kilowatt) و `res/values-ar/strings.xml` (كيلو وات). iOS: `CFBundleDisplayName` (و `InfoPlist.strings` لكل لغة لو عايز نفس الفكرة).
- غيّر `title` في `MaterialApp` لـ `'app_name'.tr()` (لو لسه متغيّرش).
- الأيقونة: ضيف `flutter_launcher_icons` (dev) وإعداداته في `pubspec.yaml`: `image_path: assets/images/icon.png`، `adaptive_icon_background: "#0A6B66"` (أو لون الخلفية الفعلي)، `adaptive_icon_foreground: assets/images/icon_foreground.png`، و `remove_alpha_ios: true`.
- الأمر: `dart run flutter_launcher_icons`. وقول المستخدم يمسح التطبيق من الجهاز ويثبّته من جديد عشان الأيقونة تتحدث.
- راجع إن اسم الـ `package`/`bundle id` مش هيتغيّر (مش مطلوب) وإن Firebase ما اتأثرش.

### [ ] الخطوة 27: Splash الأصلي (Native)
**ارفع لي:** `pubspec.yaml`
- ضيف `flutter_native_splash` (dev) وإعداداته: `color: "#0A6B66"` و `color_dark: "#0A4F50"` (أو قريب منهم)، `image: assets/images/logo.png`، وقسم `android_12` بنفس الألوان والصورة. بدون branding.
- الأمر: `dart run flutter_native_splash:create`.
- الهدف: متبقاش في وميض أبيض وقت فتح التطبيق، ويتسلّم لشاشة Splash الفلاتر من غير قفزة في اللون.

### [ ] الخطوة 28: شاشة Splash جوه التطبيق (Flutter)
**ارفع لي:** `core/router/app_router.dart`, `core/theme/app_theme.dart`, `main.dart`
- `screens/splash_screen.dart`: خلفية بنفس لون الـ native splash، اللوجو يظهر بـ fade + scale خفيف، واسم "كيلو وات" تحته (بـ `tr('app_name')`) وسطر مختصر اختياري. الأنيميشن حوالي ثانية ونص بحد أدنى.
- ده المسار `/splash` (الـ initial location). الـ Redirect من الخطوة 11 بيحوّل بعد ما يخلص التحميل (auth + `settingsLoaded`) **وبعد الحد الأدنى للأنيميشن**، من غير ما نأخر المستخدم أكتر من اللازم.
- لازم يبان كويس في الداكن والفاتح وفي RTL و LTR.
- لو في `Hive` أو `Firebase` initialization بطيئة، خليها تتم قبل `runApp` أو أثناء الـ splash مش بعده.

---

## المرحلة ز: مراجعة نهائية

### [ ] الخطوة 29: تنضيف ومراجعة
- شيل أي كود أو imports أو نصوص عربي ثابتة اتنسيت (`grep` على الحروف العربية جوه ملفات `lib/` ما عدا البرومبت).
- راجع إن كل `Colors.xxx` المتبقية مقصودة.
- اطلب من المستخدم يجرّب السيناريو: أول تشغيل (Splash) ← الدخول وتغيير اللغة والثيم قبل التسجيل ← Onboarding ← قراءة بالصوت وبالـ OCR (إضافة وتعديل) ← تعديل/حذف قراءة ← تبديل اللغة والثيم من حسابي ← إشعارات ← تسجيل خروج ← دخول بحساب تاني (والتأكد إن مفيش بيانات اتخلطت من الكاش) ← حذف حساب.
- ذكّر المستخدم: **يعمل Revoke لمفتاح Gemini الحالي** لو لسه معملش، ويراجع أسعار الشرائح مع التعريفة الرسمية، ويراجع Firestore Rules.

---

## سجل التقدم
(كلود يضيف هنا سطر بعد كل خطوة)
- الخطوة 1: كانت متنفّذة فعلًا في `main.dart` اللي المستخدم رفعه: `GestureDetector(behavior: HitTestBehavior.translucent, onTap: unfocus)` لافّ الـ child جوه `Directionality` في `MaterialApp.builder` (والـ child هو الـ Navigator فبيغطي الـ Dialogs والـ Bottom Sheets). اتعلّمت `[x]` من غير تعديل.
- الخطوة 2: في `screens/readings_history_screen.dart` اتشال `enableOcr: false` من `SmartInputSuffixButtons` في `_EditReadingDialog`، فزرار الـ OCR بقى ظاهر جنب الصوت في تعديل القراءة. راجعت كل الأماكن: إضافة قراءة (`add_reading_sheet.dart`) وتعديل قراءة الاتنين ظاهرين. الـ Onboarding الاتنين ظاهرين في أول مرة، وفي وضع التعديل لو في قراءات مسجّلة الحقل نفسه مقفول (من الخطوة 14 في الخطة الأولى) فالزراير مخفية قصدًا.
- الخطوة 3: `widgets/voice_and_ocr_inputs.dart`: كل رسائل الـ OCR والصوت (مفيش أرقام، مفيش نت، timeout، مشكلة مفتاح/سيرفر، خدمة الصوت مش متاحة، فشل فتح الكاميرا) بقت في `AlertDialog` بـ `useRootNavigator: true` عبر دالة واحدة `_showMessageDialog` (بتاخد title وmessage وقايمة actions)، وكل النصوص مجمّعة في كلاس `_Msg` عشان تتحوّل لـ `tr()` في الخطوة 23. وقت الـ OCR بيظهر Dialog تحميل "جاري قراءة العداد..." فيه زرار إلغاء (بيلغي الطلب بـ `CancelToken`) واتقفل في `finally`. لو الطلب عدّى 20 ثانية (أو timeout من الشبكة) بيظهر "الأمر أخد وقت" بخيارين: حاول تاني / هكتب الرقم بنفسي. أخطاء الـ OCR فيها زرار "حاول تاني" (إلا مشكلة المفتاح)، و"مفيش أرقام" فيها "صوّر تاني". `services/gemini_ocr_service.dart`: اتضاف `OcrErrorType` و`OcrException` (بتتفرّق بين مفتاح ناقص / timeout / مفيش نت / خطأ سيرفر بكوده / إلغاء)، و`extractMeterNumbers(file, {cancelToken})`، وتفاصيل الأخطاء التقنية بتتطبع في الـ debug log بس ومبتتعرضش للمستخدم. الـ spinner الصغير اللي كان في مكان زرار الـ OCR اتشال (الـ Dialog مكانه). الصوت ماتغيّرش غير في الرسالة (الخطوة 5 و6 هيشتغلوا عليه).
- الخطوة 4: `services/gemini_ocr_service.dart`: الموديل بقى `gemini-3.5-flash-lite` (افتراضيه تفكير MINIMAL)، و`thinkingConfig.thinkingLevel = 'minimal'` (متتبعتش معاه thinkingBudget)، و`mediaResolution = MEDIA_RESOLUTION_MEDIUM` (ثابت يتغيّر لـ LOW لو لسه بطيء)، و`maxOutputTokens = 128`، وشيلت `temperature` (Flash-Lite بيتجاهلها)، وحطيت `maxItems: 4` للـ readings. البرومبت اتقصّر. التايم أوت: connect 8 / send 12 / receive 15 ثانية (والـ 20 ثانية الكلية في الواجهة زي ما هي). في الـ debug log بيطبع الوقت بالمللي ثانية وحجم الصورة وعدد التوكنز لكل طلب. اتضاف `OcrErrorType.badKey` (Gemini بيرجّع 400 لما المفتاح غلط فبنفرّقه من النص). `widgets/voice_and_ocr_inputs.dart`: `pickImage` بقى `maxWidth/maxHeight = 1024` و`imageQuality = 70` (ثوابت `_ocrMaxSide` و`_ocrJpegQuality` في أول الـ State). لو الموديل رجّع 404 في الـ log، ارجع لـ `gemini-3.5-flash` في `_model`.
  (تصحيح من المستخدم على الخطوة 4: `pickImage` بياخد `maxWidth/maxHeight` كـ `double` فاتضاف `.toDouble()` على `_ocrMaxSide`.)
- الخطوة 5: **السبب:** `AndroidManifest.xml` كان ناقصه `RECORD_AUDIO` و`INTERNET` وعنصر `<queries>` لـ `android.speech.RecognitionService` (من Android 11 من غيره `initialize()` بترجّع false على طول وده كان العرض بالظبط). اتضافوا. `Info.plist` اتضاف فيه `NSMicrophoneUsageDescription` و`NSSpeechRecognitionUsageDescription` (وكمان `NSCameraUsageDescription` و`NSPhotoLibraryUsageDescription` عشان الـ OCR على iOS). `widgets/voice_and_ocr_inputs.dart`: جلسة الصوت بقت في Dialog "بسمعك..." (`_VoiceListeningDialog`) فيه النص المسموع لحظيًا وزراير إلغاء/إيقاف، وبيتقفل لوحده لما الكلام يخلص، والنتيجة بتتحط في الحقل بعد ما تبقى نهائية بس. الـ locale: `ar_EG` ثم أي `ar_*` ثم لغة الجهاز (مع ملحوظة في النافذة لو رجعنا للغة الجهاز). `initialize` بترجّع false فبنفرّق بين "الإذن مرفوض" و"مفيش خدمة صوت على الجهاز" بـ `hasPermission`. أخطاء المحرّك (`error_no_match`, `error_network`, `error_language_not_supported`...) بتتحوّل لرسايل واضحة وبتتطبع في الـ debug log. `SpeechToText` singleton فبنبعتله callbacks ثابتة (`_SpeechHub`) بتحوّل للنافذة الحالية. استخدمنا `listenOptions: SpeechListenOptions(partialResults, cancelOnError)` و`listenFor: 20s` و`pauseFor: 3s`. تحويل الكلمات لأرقام لسه بالطريقة القديمة (ارقام بس) والخطوة 6 هتعمل الـ parser.
- الخطوة 6: ملف جديد `core/spoken_number_parser.dart` فيه `String? parseSpokenNumber(String text)` (دالة نقية). بتطبّع النص (أرقام عربية-هندية/فارسية، تشكيل، أ/إ/آ→ا، ة→ه، ى→ي، ئ→ي، ث→ت)، وتقسّم الكلام لتتابعات، وبتفهم: أرقام مكتوبة ("2,354" و"2 354" و"2 3 5 4"، "٢٣٥٤٫٥")، رقم رقم ("اتنين تلاتة خمسة أربعة" ← 2354)، أعداد مركبة بالعامية والفصحى (آحاد، حداشر...تسعتاشر، "ثلاثة عشر"، عشرين...تسعين، ميه/ميتين/تلتميه...تسعميه أو "تلات ميه"، ألف/ألفين/تلات تلاف/عشرين ألف/ميه ألف، مليون) مع "و" العطف الملزوقة ("وخمسين")، والكسور ("فاصلة" و"نقطة" + أرقام، و"ونص" ← .5). بترجّع null لو الترتيب غلط ("عشرين تلاتين"، "ميه ميه") أو في أكتر من رقم مفصول بكلمة ("ألف جنيه ومية") عشان متطلعش رقم غلط من غير ما نحس، أما الكلام الزيادة على الأطراف ("القراءة ألف وميتين") فبيتجاهل. `InputAssistUtils.extractNumericValue` في `widgets/voice_and_ocr_inputs.dart` بقت بتنادي الـ parser (فالصوت بيستخدمه من غير تغيير تاني)، وفضلت رسالة "مفهمتش رقم من الكلام" لما يرجّع null. اتضاف `test/spoken_number_parser_test.dart` (96 حالة). الإنجليزي هيتضاف في الخطوة 25. **اللي المستخدم لازم يعمله:** يحط `spoken_number_parser.dart` في `lib/core/` و`spoken_number_parser_test.dart` في `test/` ويشغّل `flutter test test/spoken_number_parser_test.dart`.