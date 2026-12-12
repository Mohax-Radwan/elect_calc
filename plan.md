# خطة تعديل أبليكيشن حاسبة الكهرباء

> **تعليمات لكلود (اقرأها الأول):**
> 1. اقرأ الملف ده كله، وبعدين اقرأ ملفات الـ Dart اللي في الخطوة اللي هتشتغل عليها بس.
> 2. نفّذ **أول خطوة مش متعلّمة `[x]`** بس، ومتعملش خطوتين مع بعض.
> 3. بعد ما تخلص: علّم الخطوة `[x]` واكتب سطر قصير في آخر الملف تحت "سجل التقدم" فيه إيه اللي اتغيّر وأي ملفات جديدة اتعملت.
> 4. وقّف واستنى المستخدم يقولك كمّل.
> 5. اكتب الكود كامل للملفات اللي اتغيّرت (مش snippets) عشان المستخدم ينسخ ويلزق.

---

## معلومات ثابتة عن المشروع (متغيّرش فيها)

- Flutter + **Cubit** (`flutter_bloc`) + Firebase Auth + Cloud Firestore. الواجهة RTL وكل النصوص بالعربي المصري.
- الملفات: `main.dart`, `cubit/electricity_cubit.dart`, `models/app_models.dart`, `services/gemini_ocr_service.dart`, `widgets/voice_and_ocr_inputs.dart`, و screens: `auth_screens`, `meter_calculator_screen`, `charts_and_budget_screen`, `appliances_screen`, `profile_screen`.
- Firestore: `users/{uid}` (email, createdAt, monthlyBudget) و `users/{uid}/readings/{id}` و `users/{uid}/appliances/{id}`.
- الحساب **دايمًا بنظام الشرائح** (ElectricityTariffCalculator). **مفيش** اختيار نوع عداد (كارت/فاتورة) ولا منزلي/تجاري. اتشال من الفكرة.
- متضيفش مكتبة state management تانية. كمّل بـ Cubit.

## الفرق بين الفلو المطلوب والمشروع الحالي

| الفلو المطلوب | الموجود دلوقتي |
|---|---|
| إعدادات أول مرة (بداية الدورة، قراءة البداية، تنبيهات) | مفيش |
| شاشة رئيسية فيها الاستهلاك + التكلفة + الشريحة + زر إضافة قراءة | مفيش، أول تاب هو الحاسبة |
| إدخال القراءة الحالية بس (السابقة أوتوماتيك) | بيطلب السابقة والحالية كل مرة |
| تنبيه لو القراءة أقل من السابقة (إلا لو تصفير/تغيير عداد) | بيرفض وخلاص |
| تعديل قراءة قديمة + ملاحظة | حذف بس |
| متوسط يومي + توقع آخر الشهر + اكتشاف القفزات | مفيش |
| مقارنة الفترات + توزيع الاستهلاك | bar chart للقراءات + pie للميزانية بس |
| تنبيهات الشريحة وتذكير بالقراءة | مفيش |

---

## الخطوات

### [x] الخطوة 0: أمان مفتاح Gemini (لازم الأول)
**الملفات:** `services/gemini_ocr_service.dart` + ملفين جداد في `core/constants/` + `.gitignore`
- المفتاح اتشال من `gemini_ocr_service.dart` واتنقل لـ `core/constants/api_keys.dart` (كلاس `ApiKeys` فيه `geminiApiKey`)، والخدمة بتستورده.
- `core/constants/api_keys.dart` اتضاف في `.gitignore` بالسطر: `lib/core/constants/api_keys.dart`
- ملف `core/constants/api_keys.example.dart` (من غير مفتاح حقيقي) بيتعمله commit عشان الشكل يفضل معروف.
- لو الملف كان اتعمله commit قبل كده: `git rm --cached lib/core/constants/api_keys.dart`
- على المستخدم: يعمل **Revoke للمفتاح القديم** من Google AI Studio ويحط مفتاح جديد في `api_keys.dart`، ويراجع Firestore Rules (كل مستخدم يقرا ويكتب في `users/{uid}` بس).
- ملحوظة: المفتاح بيفضل جوه ملف الـ APK برضه (زي أي طريقة تانية)، فمناسب لمشروع التخرج. للنشر الحقيقي يتنقل لـ backend وسيط.

### [x] الخطوة 1: موديل الإعدادات
**الملفات:** `models/app_models.dart`
- ضيف كلاس `UserSettings`: `billingCycleDay` (1-28، الافتراضي 1)، `startingReading` (double?)، `alertTierEnabled` (bool)، `alertTierThresholdKwh` (double، الافتراضي 20)، `reminderEnabled` (bool)، `onboardingDone` (bool).
- فيه `toMap` و `fromMap` بقيم افتراضية آمنة لو الحقل ناقص.
- ضيف في `ElectricityTariffCalculator` قايمة `tierLimits = [50, 100, 200, 350, 650, 1000]` ودالة `nextTierLimit(double kwh)` ترجّع حد الشريحة الجاية (أو null في الأخيرة). بس كده، متغيّرش في الحساب.

### [x] الخطوة 2: تخزين الإعدادات في الـ Cubit
**الملفات:** `cubit/electricity_cubit.dart`
- ضيف `settings` في `ElectricityState` (و `copyWith`).
- خزّنها جوه `users/{uid}` في حقل `settings` (map)، واسمع لها في `_listenToUserData` مع الميزانية.
- ضيف `updateSettings(UserSettings s)`.
- `_emptyState()` يبقى فيه `UserSettings` افتراضي.

### [x] الخطوة 3: شاشة الإعدادات الأولية (Onboarding)
**الملفات:** ملف جديد `screens/onboarding_screen.dart` + `main.dart`
- شاشة واحدة بسيطة فيها: يوم بداية الدورة (Dropdown 1-28)، قراءة البداية الحالية (اختياري، مع زراير الصوت والـ OCR الموجودين `SmartInputSuffixButtons`)، سويتش "نبهني قبل الشريحة الأعلى"، سويتش "ذكّرني بتسجيل القراءة"، وزر "ابدأ".
- في `AuthGate`: لو المستخدم داخل وـ `settings.onboardingDone == false` افتح الـ Onboarding بدل `MainNavigationScreen` (استنى لحد ما `state.settingsLoaded == true` عشان متظهرش الشاشة غلط، الحقل ده اتضاف في الخطوة 2).
- نفس الشاشة هنعيد استخدامها في الخطوة 14 للتعديل.

### [x] الخطوة 4: حسابات الفترة (دوال بس من غير UI)
**الملفات:** ملف جديد `core/period_calculator.dart` (دوال static نقية) + `cubit/electricity_cubit.dart`
- من `billingCycleDay` و تاريخ النهارده: احسب بداية ونهاية الدورة الحالية وعدد الأيام اللي عدّت وعدد أيام الدورة.
- استهلاك الفترة الحالية = آخر قراءة في الدورة − (آخر قراءة قبل بداية الدورة، أو `startingReading` لو مفيش).
- المتوسط اليومي = الاستهلاك ÷ الأيام اللي عدّت.
- التوقع = المتوسط اليومي × أيام الدورة، والتكلفة المتوقعة من `calculateCostEgp`.
- ضيف في `ElectricityState` getters: `periodKwh`, `periodCost`, `dailyAverageKwh`, `projectedKwh`, `projectedCost`, `periodBreakdown` (TariffBreakdown).
- استبدل `latestMonthCost` و `latestMonthKwh` باللي فوق وعدّل أي مكان بيستخدمهم.

### [x] الخطوة 5: الشاشة الرئيسية (Home)
**الملفات:** ملف جديد `screens/home_screen.dart` + `main.dart`
- كروت: إجمالي استهلاك الفترة، التكلفة التقديرية، الشريحة الحالية + المتبقي للشريحة الجاية (استخدم `periodBreakdown`)، المتوسط اليومي والتوقع لآخر الشهر.
- زر كبير "إضافة قراءة" (لسه مش شغال، هيفتح الـ sheet في الخطوة 6).
- لو مفيش قراءات اعرض رسالة بسيطة تشجعه يضيف أول قراءة.
- خلي الـ Home أول تاب في `NavigationBar`: الرئيسية، القراءات، التحليلات، الأجهزة، حسابي (التاب "القراءات" هيبقى شاشة `MeterCalculatorScreen` مؤقتًا لحد الخطوة 8).

### [x] الخطوة 6: إضافة قراءة بالقراءة الحالية بس
**الملفات:** ملف جديد `widgets/add_reading_sheet.dart` + `cubit/electricity_cubit.dart` + `models/app_models.dart`
- Bottom sheet فيه: القراءة الحالية (مع الصوت والـ OCR)، التاريخ (الافتراضي النهارده)، ملاحظة اختيارية.
- القراءة السابقة بتتجاب أوتوماتيك: آخر قراءة مسجلة أو `startingReading`. لو مفيش خالص، أول قراءة بتتسجل كقراءة بداية من غير استهلاك.
- ضيف `note` (String?) في `MeterRecord` (`toMap`/`fromMap` تقبل غيابه).
- عدّل `addMeterRecord` ياخد `curr`, `date`, `note` ويحسب السابقة جواه.
- بعد الحفظ اعرض نتيجة الحساب (الشريحة والتفاصيل) في Dialog أو SnackBar بدل ما تبقى متخزنة في State الشاشة.
- الزر في الـ Home يفتح الـ sheet.

### [x] الخطوة 7: القراءة الأقل من السابقة (تصفير أو تغيير عداد)
**الملفات:** `widgets/add_reading_sheet.dart` + `models/app_models.dart` + `cubit/electricity_cubit.dart`
- لو الحالية < السابقة: اعرض Dialog "القراءة أقل من السابقة، هل ده تصفير أو تغيير عداد؟" (نعم / لا، هصحح الرقم).
- لو نعم: احفظ القراءة بعلامة `isReset: true` (حقل جديد في `MeterRecord` افتراضي false) والاستهلاك = القراءة الحالية من الصفر.
- لو لا: ارجع للإدخال من غير حفظ.
- حدّث حسابات الفترة (الخطوة 4) إنها تتعامل مع `isReset` صح.

### [x] الخطوة 8: شاشة سجل القراءات + تعديل وحذف
**الملفات:** ملف جديد `screens/readings_history_screen.dart` + `cubit/electricity_cubit.dart`
- انقل قايمة "سجل القراءات السابقة" من `meter_calculator_screen` لشاشة جديدة، وبعدين امسح `meter_calculator_screen.dart` وشيل الاستيراد من `main.dart`، وامسح دالة `addMeterRecord(prev, curr)` القديمة من الـ Cubit (الخطوة 6 سابتها عشان الشاشة القديمة تفضل تشتغل). التاب التاني يفتح السجل.
- كل عنصر فيه: الاستهلاك، التكلفة، الشريحة، التاريخ، الملاحظة.
- ضيف تعديل (القراءة، التاريخ، الملاحظة) وحذف.
- بعد أي تعديل أو حذف أعد حساب `previousReading` و `consumptionKwh` و `costEgp` للقراءة المتأثرة والقراءة اللي بعدها مباشرة (في Batch واحد على Firestore). القراءة اللي `isReset` ليها دايمًا `previousReading = 0` والاستهلاك = القراءة نفسها: متغيّرهاش لما تتعدل القراءة اللي قبلها، ولو القراءة المعدّلة نفسها `isReset` خلّي `previousReading = 0`.

### [x] الخطوة 9: التحليلات - مقارنة الفترات
**الملفات:** `screens/charts_and_budget_screen.dart` (أو غيّر اسمها `analytics_screen.dart`) + `core/period_calculator.dart`
- جمّع القراءات لفترات (حسب `billingCycleDay`) واحسب استهلاك وتكلفة كل فترة.
- كارت "الفترة دي مقابل اللي فاتت": الفرق بالك.و.س والجنيه والنسبة المئوية، وسهم لأعلى/لأسفل بلون مناسب.
- حوّل الـ Bar Chart الحالي يعرض استهلاك كل **فترة** بدل كل قراءة.

### [x] الخطوة 10: التحليلات - توزيع الاستهلاك اليومي
**الملفات:** نفس شاشة التحليلات + `core/period_calculator.dart`
- بين كل قراءتين وزّع الاستهلاك بالتساوي على الأيام اللي بينهم، وارسم chart (أعمدة أو خط) لاستهلاك كل يوم في الفترة الحالية.
- اكتب تحته جملة بسيطة: "أعلى فترة استهلاك كانت من ... إلى ...".

### [x] الخطوة 11: الميزانية على التوقع
**الملفات:** شاشة التحليلات + الـ Home
- شريط الميزانية يتحسب على `periodCost` بدل آخر قراءة.
- ضيف سطر: "بالمعدل ده هتوصل لـ X ج.م آخر الدورة" بلون أحمر لو أعلى من الميزانية.
- الـ Pie Chart يفضل زي ما هو (المستهلك مقابل المتبقي) لكن على بيانات الفترة.

### [x] الخطوة 12: اكتشاف القفزات الغير طبيعية
**الملفات:** `core/period_calculator.dart` + `widgets/add_reading_sheet.dart` + الـ Home
- بعد ما تتسجل قراءة: احسب متوسط الاستهلاك اليومي للفترة اللي بينها وبين اللي قبلها، وقارنه بمتوسط آخر القراءات. لو أعلى من **1.5×** (اجعل الرقم ثابت واضح في الكود) اعرض ملحوظة: "استهلاكك زاد عن المعتاد، راجع إيه اللي حصل".
- لو في ملاحظة مكتوبة على القراءة اعرضها مع الجملة دي.
- نفس التنبيه يظهر كبانر صغير في الـ Home لآخر قراءة.

### [x] الخطوة 13: تنبيهات الشريحة داخل الأبليكيشن
**الملفات:** الـ Home + `widgets/add_reading_sheet.dart`
- لو `alertTierEnabled` ومتبقي أقل من `alertTierThresholdKwh` على الشريحة الجاية (أو التوقع هيعدّيها): بانر أصفر في الـ Home وـ SnackBar بعد حفظ القراءة: "فاضلك X ك.و.س وتدخل شريحة أعلى، خفف الأحمال لو تقدر".
- في أول شريحة (والأخيرة) راعي إن `nextTierLimit` ممكن يرجع null.

### [x] الخطوة 14: شاشة الإعدادات من حسابي
**الملفات:** `screens/profile_screen.dart` + `screens/onboarding_screen.dart`
- ضيف عنصر "إعدادات الحساب" يفتح نفس فورم الـ Onboarding بوضع تعديل (من غير زر ابدأ، فيه حفظ).
- تغيير يوم بداية الدورة أو قراءة البداية يحدّث الأرقام فورًا لأن كله بيتحسب من القراءات (من غير ما نعدّل السجل القديم). اتأكد من ده.

### [x] الخطوة 15: الإشعارات الفعلية (Local Notifications)
**الملفات:** `pubspec.yaml` + ملف جديد `services/notification_service.dart` + `main.dart`
- ضيف `flutter_local_notifications` (و `timezone` لو محتاجها) واطلب إذن الإشعارات.
- تذكير دوري بتسجيل القراءة (أسبوعي، وعند نهاية الدورة) لو `reminderEnabled`.
- إشعار الشريحة بعد حفظ قراءة لو الشرط في الخطوة 13 اتحقق.
- لغي/أعد جدولة التذكير لما المستخدم يغيّر الإعدادات أو يسجل خروج.

### [x] الخطوة 16: تنضيف ومراجعة نهائية
- صحّح اسم "الشريحة الثالثة (0 - 200)" لـ (101 - 200) في `app_models.dart`.
- اطلب من المستخدم يراجع أسعار الشرائح والرسوم الثابتة مع أحدث تعريفة رسمية، لأن الأسعار ممكن تتغيّر.
- شيل أي كود أو imports مش مستخدمة (ومنها الـ `_calculatedKwh` القديم لو لسه موجود).
- راجع سيناريو كامل: مستخدم جديد → Onboarding → قراءة أولى → قراءة تانية → قراءة أقل (تصفير) → تعديل قراءة → حذف → تغيير يوم الدورة → حذف حساب.

---

## سجل التقدم
(كلود يضيف هنا سطر بعد كل خطوة)
- الخطوة 0: المفتاح اتنقل لـ `core/constants/api_keys.dart` (في .gitignore) مع `api_keys.example.dart`، واسم الموديل `gemini-3.5-flash` متأكد إنه صالح. المستخدم لسه لازم يعمل Revoke للمفتاح القديم ويراجع Firestore Rules.
- الخطوة 1: في `models/app_models.dart` اتضاف كلاس `UserSettings` (billingCycleDay, startingReading, alertTierEnabled, alertTierThresholdKwh, reminderEnabled, onboardingDone) مع `copyWith(clearStartingReading)` و`toMap`/`fromMap(Map?)` بقيم افتراضية. واتضاف `ElectricityTariffCalculator.tierLimits` و`nextTierLimit(kwh)` (بترجع null بعد 1000). الحساب نفسه ماتغيّرش.
- الخطوة 2: في `cubit/electricity_cubit.dart` اتضاف `settings` و`settingsLoaded` في `ElectricityState` (و`copyWith`)، ومستند المستخدم بيتسمع له مرة واحدة للميزانية والإعدادات، وفيه `updateSettings(UserSettings)` بتكتب في `users/{uid}.settings`. المستخدمين القدام (من غير settings) هيطلعلهم `onboardingDone=false`.
- الخطوة 3: ملف جديد `screens/onboarding_screen.dart` (`OnboardingScreen({isEditing = false})`: يوم الدورة Dropdown 1-28، قراءة البداية مع الصوت/OCR، سويتشين، زر ابدأ/حفظ). و`main.dart`: `AuthGate` بقى بيستنى `settingsLoaded` وبيفتح الـ Onboarding لو `onboardingDone == false`. في الخطوة 14 استخدم `OnboardingScreen(isEditing: true)`.
- الخطوة 4: ملف جديد `core/period_calculator.dart` (`PeriodCalculator.summarize` و`PeriodSummary`). في `ElectricityState` اتشالوا `latestMonthCost/latestMonthKwh` واتضافوا `periodSummary, periodKwh, periodCost, periodBreakdown, dailyAverageKwh, projectedKwh, projectedCost`. `charts_and_budget_screen.dart` بقى بيستخدم `periodCost`. الأيام بتتحسب لحد تاريخ آخر قراءة، ولسه `isReset` متعالجش (الخطوة 7).
- الخطوة 5: ملف جديد `screens/home_screen.dart` (`HomeScreen(onAddReading)`: فترة الدورة، الاستهلاك والتكلفة، كارت الشريحة مع شريط تقدم، المتوسط والتوقع، حالة فاضية، وFAB إضافة قراءة). `main.dart`: 5 تابات (الرئيسية، القراءات=MeterCalculatorScreen مؤقتاً، التحليلات، الأجهزة، حسابي) وزر الإضافة بيفتح تاب القراءات (index 1) لحد الخطوة 6.
- الخطوة 6: ملف جديد `widgets/add_reading_sheet.dart` (`showAddReadingSheet(context)`: القراءة الحالية بالصوت/OCR، التاريخ، ملاحظة، والسابقة أوتوماتيك، وبعد الحفظ Dialog فيه النتيجة). `MeterRecord` فيه `note` اختياري. الـ Cubit: `addReading({current, date, note})` الجديدة + getters `lastRecord` و`lastReading` في الـ State. القراءة الأقل من السابقة لسه بتتمنع برسالة (الخطوة 7). زر الرئيسية بقى بيفتح الـ sheet. `addMeterRecord` القديمة لسه موجودة للشاشة القديمة وهتتمسح في الخطوة 8.
- الخطوة 7: `MeterRecord.isReset` (افتراضي false). في الـ sheet لو الحالية < السابقة بيظهر Dialog (أيوه عداد جديد / لا هصحح). الـ Cubit: `addReading(..., isReset)` بيحسب الاستهلاك من الصفر ويخزن previousReading=0. `PeriodCalculator.summarize` بقى استهلاك الدورة = مجموع `consumptionKwh` لقراءات الدورة (بدل آخر قراءة − قراءة البداية)، فالتصفير بيتحسب صح.
- الخطوة 8: ملف جديد `screens/readings_history_screen.dart` (سجل القراءات + FAB إضافة + قايمة تعديل/حذف + Dialog تعديل). الـ Cubit: `updateRecord(id, current, date, note)` بترجّع رسالة خطأ أو null، و`deleteRecord` بيعيد حساب القراءة اللي بعدها في Batch (القراءة اللي `isReset` متتغيرش، وقراءة عادية بقت أقل من اللي قبلها بتتحول isReset). اتشالت `addMeterRecord` القديمة. `main.dart` تاب القراءات بقى `ReadingsHistoryScreen`. المستخدم لازم يمسح `meter_calculator_screen.dart` يدوياً.
- الخطوة 9: في `core/period_calculator.dart` اتضافوا `PeriodTotal` و`PeriodComparison` و`PeriodCalculator.history(records, settings, now)` (دورات من أول قراءة لحد الحالية، آخر عنصر هو الحالية) و`compareWithPrevious(history, summary)` (بتقارن **توقع** الدورة الحالية بالدورة السابقة، وبترجّع null لو مفيش بيانات كفاية) مع ثابت `minDaysForReliableProjection = 7`. في `charts_and_budget_screen.dart` (اسمه لسه زي ما هو) اتضاف كارت "الدورة دي مقابل اللي فاتت" (سهم وفرق بالك.و.س والجنيه والنسبة) والـ Bar Chart بقى عمود لكل دورة (آخر 6، الحالية برتقالي). الحسابات بتتعمل في الشاشة من `state.records` و`state.settings` من غير تعديل في الـ Cubit.
- الخطوة 10: في `core/period_calculator.dart` اتضافوا `DailyPoint` و`UsageSegment` و`DailyDistribution` و`PeriodCalculator.dailyDistribution(records, settings, now)` (بتوزّع استهلاك كل قراءة بالتساوي على الأيام اللي بينها وبين اللي قبلها، بس الأيام اللي جوه الدورة الحالية، فمجموع الأيام = استهلاك الدورة؛ القراءة الأولى من غير سابقة مش بتتوزّع؛ الأيام لحد تاريخ آخر قراءة). في `charts_and_budget_screen.dart` اتضاف Bar Chart لاستهلاك كل يوم في الدورة الحالية وتحته جملة "أعلى فترة استهلاك كانت من ... إلى ..." (على أساس أعلى متوسط يومي بين قراءتين)، وحالة فاضية لو مفيش استهلاك.
- الخطوة 11: في `charts_and_budget_screen.dart` كارت الميزانية بقى فيه سطر "بالمعدل ده هتوصل لـ X ج.م آخر الدورة" (أحمر ومعاه قيمة التجاوز لو أعلى من الميزانية، تيل و"في حدود الميزانية" لو لأ، وتنبيه إنه تقريبي لو الدورة أقل من 7 أيام)، بيظهر بس لو في قراءات في الدورة. شريط الميزانية والـ Pie Chart كانوا أصلاً على `periodCost` من الخطوة 4 فمتغيّروش. في `home_screen.dart` كارت المتوسط والتوقع بقى فيه سطر بيقارن التكلفة المتوقعة بالميزانية (أحمر لو أعلى).
- الخطوة 12: في `core/period_calculator.dart` اتضافوا `SpikeInfo` وثوابت `spikeRatio = 1.5` و`spikeMinDailyKwh = 1.0` و`spikeBaselineReadings = 3` و`PeriodCalculator.detectSpike(records, recordId)` و`detectLatestSpike(records)` (بتقارن المتوسط اليومي بين القراءة واللي قبلها بالمتوسط اليومي لآخر 3 قراءات قبلها؛ بترجّع null لو أقل من قراءتين قبلها أو القراءة isReset، والقراءات isReset مش بتدخل في المعتاد). ملف جديد `widgets/spike_banner.dart` (`SpikeBanner`) بيعرض الجملة + ملاحظة القراءة لو موجودة. بيظهر في Dialog نتيجة الحفظ (`add_reading_sheet.dart`) وكبانر في أعلى الـ Home (`home_screen.dart`) لآخر قراءة.
- الخطوة 13: في `core/period_calculator.dart` اتضاف `TierAlert` (حد الشريحة، المتبقي، isProjected، `message`) و`PeriodCalculator.tierAlert(summary, settings)`: بترجّع تنبيه لو `alertTierEnabled` وفي استهلاك، والمتبقي للشريحة الجاية <= `alertTierThresholdKwh`، أو التوقع هيعدّي الحد (بعد 7 أيام من الدورة بس)؛ وبترجّع null في الشريحة الأخيرة (`nextTierLimit == null`). ملف جديد `widgets/tier_alert_banner.dart` (`TierAlertBanner` أصفر). الـ Home بيعرضه تحت بانر القفزة، و`add_reading_sheet.dart` بيعرض SnackBar بنفس الرسالة بعد ما Dialog النتيجة يتقفل. مفيش UI لتغيير `alertTierThresholdKwh` (ثابت 20 من الإعدادات الافتراضية).
- الخطوة 14: `profile_screen.dart` فيه عنصر "إعدادات الحساب" بيفتح `OnboardingScreen(isEditing: true)` (من غير زر ابدأ، فيه حفظ ورجوع وSnackBar). اتأكدت إن تغيير **يوم بداية الدورة** بيحدّث الرئيسية والتحليلات فورًا (كله بيتحسب من القراءات والإعدادات). لكن **قراءة البداية** مش بتغيّر أرقام قراءات اتسجلت قبل كده (استهلاك أول قراءة متخزّن وقت تسجيلها)، فـ `onboarding_screen.dart` في وضع التعديل بيقفل الحقل لو في قراءات مسجّلة (ومعاه رسالة)، عشان متحصلش حالة متضاربة (مثلاً رفض تعديل أول قراءة لأنها أقل من قراءة البداية الجديدة).
- الخطوة 15: ملف جديد `services/notification_service.dart` (`NotificationService.instance`: `init`, `requestPermission`, `syncReminders(settings, now)`, `showTierAlert(alert)`, `cancelAll`). التذكيرات بتتجدول كإشعارات لمرة واحدة (أسبوعي الساعة 8 مساءً لـ 8 أسابيع + آخر يوم في الدورة الحالية والجاية) بـ `AndroidScheduleMode.inexactAllowWhileIdle` وبتحويل الوقت المحلي لـ UTC من غير محتاجين `flutter_timezone`. في `main.dart`: `NotificationService.init()` قبل `runApp`، و`BlocListener` فوق الـ MaterialApp بيعيد الجدولة لما الإعدادات تتحمّل أو يتغيّر `reminderEnabled`/`alertTierEnabled`/`billingCycleDay`، وبيلغي كل الإشعارات لما المستخدم يخرج أو يحذف الحساب. في `add_reading_sheet.dart` بعد SnackBar الشريحة بيظهر إشعار فعلي (`showTierAlert`). المستخدم لازم يضيف `flutter_local_notifications` و`timezone` (`flutter pub add`) ويظبط AndroidManifest وbuild.gradle (desugaring) حسب الرد.
- الخطوة 16: `app_models.dart`: اسم الشريحة الثالثة بقى (101 - 200 ك.و.س). `voice_and_ocr_inputs.dart`: اتشالت `extractAllNumbers` (مش مستخدمة) واتظبط تنسيق `_scanImageWithOcr`. `add_reading_sheet.dart`: `catch (e)` بقت `catch (_)` (متغير مش مستخدم). `electricity_cubit.dart`: `deleteAllUserData` بقت بتمسح على دفعات (400 عملية) عشان حد الـ Batch (500). مفيش `_calculatedKwh` ولا imports زيادة في باقي الملفات. على المستخدم: يراجع أسعار الشرائح والرسوم الثابتة مع أحدث تعريفة رسمية، ويعمل Revoke لمفتاح Gemini الحالي، ويجرّب سيناريو المراجعة الكامل يدوياً على الجهاز.