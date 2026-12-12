import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:elect_calc/services/local_cashe.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/period_calculator.dart';
import '../models/app_models.dart';

class ElectricityState {
  final double monthlyBudget;
  final List<MeterRecord> records;
  final List<ApplianceItem> appliances;
  final UserSettings settings;

  /// بتبقى true بعد ما مستند المستخدم (الميزانية + الإعدادات) يتحمّل من Firestore
  final bool settingsLoaded;

  ElectricityState({
    required this.monthlyBudget,
    required this.records,
    required this.appliances,
    this.settings = const UserSettings(),
    this.settingsLoaded = false,
  });

  /// أحدث قراءة مسجّلة (القراءات مترتبة من الأحدث للأقدم)
  MeterRecord? get lastRecord => records.isEmpty ? null : records.first;

  /// آخر قراءة عداد معروفة: آخر قراءة مسجّلة، أو قراءة البداية من الإعدادات
  double? get lastReading =>
      lastRecord?.currentReading ?? settings.startingReading;

  // ---------------- حسابات الدورة الحالية ----------------
  PeriodSummary get periodSummary => PeriodCalculator.summarize(
    records: records,
    settings: settings,
    now: DateTime.now(),
  );

  /// استهلاك الدورة الحالية (ك.و.س)
  double get periodKwh => periodSummary.consumptionKwh;

  /// تكلفة الدورة الحالية لحد دلوقتي
  double get periodCost =>
      ElectricityTariffCalculator.calculateCostEgp(periodKwh);

  /// تفاصيل الشريحة والحساب للدورة الحالية
  TariffBreakdown get periodBreakdown =>
      ElectricityTariffCalculator.calculateDetailedBreakdown(periodKwh);

  /// متوسط الاستهلاك اليومي
  double get dailyAverageKwh => periodSummary.dailyAverageKwh;

  /// توقع استهلاك آخر الدورة
  double get projectedKwh => periodSummary.projectedKwh;

  /// توقع تكلفة آخر الدورة
  double get projectedCost =>
      ElectricityTariffCalculator.calculateCostEgp(projectedKwh);

  double get totalAppliancesMonthlyKwh =>
      appliances.fold(0.0, (sum, item) => sum + item.monthlyKwh);

  double get totalAppliancesMonthlyCost =>
      ElectricityTariffCalculator.calculateCostEgp(totalAppliancesMonthlyKwh);

  ElectricityState copyWith({
    double? monthlyBudget,
    List<MeterRecord>? records,
    List<ApplianceItem>? appliances,
    UserSettings? settings,
    bool? settingsLoaded,
  }) {
    return ElectricityState(
      monthlyBudget: monthlyBudget ?? this.monthlyBudget,
      records: records ?? this.records,
      appliances: appliances ?? this.appliances,
      settings: settings ?? this.settings,
      settingsLoaded: settingsLoaded ?? this.settingsLoaded,
    );
  }
}

/// بيخزن بيانات كل مستخدم في Firestore بالشكل ده:
///
/// users/{uid}                  -> email, createdAt, monthlyBudget, settings (map)
/// users/{uid}/readings/{id}    -> قراءات العداد
/// users/{uid}/appliances/{id}  -> الأجهزة
///
/// وبيتابع حالة تسجيل الدخول: لما المستخدم يدخل بيحمّل بياناته،
/// ولما يخرج بيمسح اللي في الشاشة.
class ElectricityCubit extends Cubit<ElectricityState> {
  ElectricityCubit() : super(_emptyState()) {
    _authSub = FirebaseAuth.instance.authStateChanges().listen(_onAuthChanged);
  }

  static const double _defaultBudget = 500.0;

  // مفاتيح التخزين القديم على الموبايل (بنستخدمها مرة واحدة بس للنقل)
  static const _budgetKey = 'monthly_budget';
  static const _recordsKey = 'meter_records';
  static const _appliancesKey = 'appliances_list';
  static const _migratedKey = 'local_data_migrated_to_firestore';

  static ElectricityState _emptyState() => ElectricityState(
    monthlyBudget: _defaultBudget,
    records: [],
    appliances: [],
    settings: const UserSettings(),
    settingsLoaded: false,
  );

  /// كاش Hive لبيانات المستخدم الحالي (الخطوة 9)
  final LocalCache _cache = LocalCache();

  StreamSubscription<User?>? _authSub;
  StreamSubscription<dynamic>? _budgetSub;
  StreamSubscription<dynamic>? _recordsSub;
  StreamSubscription<dynamic>? _appliancesSub;
  String? _uid;

  DocumentReference<Map<String, dynamic>> get _userDoc =>
      FirebaseFirestore.instance.collection('users').doc(_uid);

  CollectionReference<Map<String, dynamic>> get _recordsCol =>
      _userDoc.collection('readings');

  CollectionReference<Map<String, dynamic>> get _appliancesCol =>
      _userDoc.collection('appliances');

  // ---------------------------------------------------------------
  // متابعة تسجيل الدخول والخروج
  // ---------------------------------------------------------------
  Future<void> _onAuthChanged(User? user) async {
    await _cancelDataSubs();
    if (isClosed) return;

    _uid = user?.uid;
    emit(_emptyState());
    if (user == null) {
      // تسجيل خروج: بنقفل الـ boxes (الملفات بتفضل على القرص لنفس المستخدم)
      if (_uid == null) await _cache.close();
      return;
    }

    final uid = user.uid;
    // الأول نعرض اللي في الكاش فورًا، من غير ما نستنى النت ولا النقل القديم
    await _loadFromCache(uid);
    if (isClosed || _uid != uid) return;

    _ensureUserDoc(user);
    await _migrateLocalDataIfAny();

    if (isClosed || _uid != uid) return;
    _listenToUserData(uid);
  }

  /// بتفتح boxes المستخدم وتبعت حالته المخزّنة (لو موجودة).
  /// `settingsLoaded` بتبقى true بس لو مستند المستخدم اتحفظ قبل كده،
  /// عشان مستخدم جديد متتفتحلوش الشاشة الرئيسية قبل ما نعرف إعداداته.
  Future<void> _loadFromCache(String uid) async {
    try {
      await _cache.open(uid);
      if (isClosed || _uid != uid) return;
      final cached = _cache.read(uid);
      if (cached == null) return;
      emit(
        state.copyWith(
          monthlyBudget: cached.monthlyBudget ?? _defaultBudget,
          settings: cached.settings,
          records: cached.records,
          appliances: cached.appliances,
          settingsLoaded: cached.hasUserDoc,
        ),
      );
    } catch (_) {
      // الكاش اختياري: لو فشل نكمّل من Firestore عادي
    }
  }

  /// بنتأكد إن مستند المستخدم موجود (من غير ما نكتب فوق الميزانية)
  void _ensureUserDoc(User user) {
    final created = user.metadata.creationTime;
    _userDoc
        .set({
          'email': user.email,
          if (created != null) 'createdAt': Timestamp.fromDate(created),
        }, SetOptions(merge: true))
        .catchError((_) {});
  }

  void _listenToUserData(String uid) {
    // مستند المستخدم فيه الميزانية والإعدادات مع بعض
    _budgetSub = _userDoc.snapshots().listen((snap) {
      // مستند مش موجود جاي من الكاش المحلي لـ Firestore: مش معناه إنه فعلاً
      // مش موجود (ممكن نكون أوفلاين). بنسيب اللي معروض ونستنى رد السيرفر.
      if (!snap.exists && snap.metadata.isFromCache) return;
      final data = snap.data();
      final budget =
          (data?['monthlyBudget'] as num?)?.toDouble() ?? _defaultBudget;
      final settings = UserSettings.fromMap(
        data?['settings'] as Map<String, dynamic>?,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            monthlyBudget: budget,
            settings: settings,
            settingsLoaded: true,
          ),
        );
        _cache.saveUser(uid, monthlyBudget: budget, settings: settings);
      }
    }, onError: (_) {});

    _recordsSub = _recordsCol.snapshots().listen((snap) {
      // نفس الفكرة: قائمة فاضية من الكاش من غير كتابات معلّقة مش موثوقة
      if (_isUnreliableEmpty(snap)) return;
      final list = snap.docs.map((d) => MeterRecord.fromMap(d.data())).toList()
        ..sort((a, b) => b.date.compareTo(a.date)); // الأحدث أولاً
      if (!isClosed) {
        emit(state.copyWith(records: list));
        _cache.saveRecords(uid, list);
      }
    }, onError: (_) {});

    _appliancesSub = _appliancesCol.snapshots().listen((snap) {
      if (_isUnreliableEmpty(snap)) return;
      final list =
          snap.docs.map((d) => ApplianceItem.fromMap(d.data())).toList()
            ..sort((a, b) => a.id.compareTo(b.id)); // بترتيب الإضافة
      if (!isClosed) {
        emit(state.copyWith(appliances: list));
        _cache.saveAppliances(uid, list);
      }
    }, onError: (_) {});
  }

  /// لقطة فاضية جاية من الكاش المحلي ومفيهاش كتابات معلّقة: ممكن تكون مجرد
  /// إن الأوفلاين مفيهوش بيانات، فمنمسحش بيها اللي في الشاشة والكاش.
  bool _isUnreliableEmpty(QuerySnapshot<Map<String, dynamic>> snap) =>
      snap.docs.isEmpty &&
      snap.metadata.isFromCache &&
      !snap.metadata.hasPendingWrites;

  Future<void> _cancelDataSubs() async {
    await _budgetSub?.cancel();
    await _recordsSub?.cancel();
    await _appliancesSub?.cancel();
    _budgetSub = null;
    _recordsSub = null;
    _appliancesSub = null;
  }

  // ---------------------------------------------------------------
  // نقل البيانات القديمة (اللي كانت على الموبايل) مرة واحدة بس
  // ---------------------------------------------------------------
  Future<void> _migrateLocalDataIfAny() async {
    if (_uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_migratedKey) == true) return;

      final recordsJson = prefs.getStringList(_recordsKey) ?? [];
      final appliancesJson = prefs.getStringList(_appliancesKey) ?? [];
      final budget = prefs.getDouble(_budgetKey);

      if (recordsJson.isNotEmpty ||
          appliancesJson.isNotEmpty ||
          budget != null) {
        final batch = FirebaseFirestore.instance.batch();
        for (final json in recordsJson) {
          final r = MeterRecord.fromJson(json);
          batch.set(_recordsCol.doc(r.id), r.toMap());
        }
        for (final json in appliancesJson) {
          final a = ApplianceItem.fromJson(json);
          batch.set(_appliancesCol.doc(a.id), a.toMap());
        }
        if (budget != null) {
          batch.set(_userDoc, {
            'monthlyBudget': budget,
          }, SetOptions(merge: true));
        }
        await batch.commit().timeout(const Duration(seconds: 15));
      }

      await prefs.remove(_budgetKey);
      await prefs.remove(_recordsKey);
      await prefs.remove(_appliancesKey);
      await prefs.setBool(_migratedKey, true);
    } catch (_) {
      // لو فشل (مفيش نت مثلاً) هنحاول تاني في المرة الجاية
    }
  }

  // ---------------------------------------------------------------
  // العمليات (الواجهة بتتحدث لوحدها من الـ listeners)
  // ---------------------------------------------------------------
  Future<void> updateBudget(double newBudget) async {
    if (_uid == null) return;
    await _userDoc.set({'monthlyBudget': newBudget}, SetOptions(merge: true));
  }

  /// بتحفظ إعدادات المستخدم في users/{uid} تحت حقل settings
  Future<void> updateSettings(UserSettings newSettings) async {
    if (_uid == null) return;
    await _userDoc.set({
      'settings': newSettings.toMap(),
    }, SetOptions(merge: true));
  }

  /// بتضيف قراءة بالقراءة الحالية بس، والسابقة بتتجاب أوتوماتيك
  /// (آخر قراءة مسجّلة أو قراءة البداية). لو دي أول قراءة خالص بتتسجل كنقطة بداية.
  /// [isReset] = true لو القراءة أقل من السابقة بسبب تصفير أو تغيير عداد.
  /// بترجّع القراءة اللي اتسجلت، أو null لو مفيش مستخدم أو القراءة أقل من السابقة من غير isReset.
  Future<MeterRecord?> addReading({
    required double current,
    DateTime? date,
    String? note,
    bool isReset = false,
  }) async {
    if (_uid == null) return null;
    // لو تصفير أو تغيير عداد: الاستهلاك محسوب من الصفر
    final prev = isReset ? 0.0 : (state.lastReading ?? current);
    if (!isReset && current < prev) return null;

    final now = DateTime.now();
    var when = date == null
        ? now
        : DateTime(
            date.year,
            date.month,
            date.day,
            now.hour,
            now.minute,
            now.second,
          );
    // لو في نفس يوم آخر قراءة، نضمن إن الترتيب يفضل صح
    final last = state.lastRecord;
    if (last != null && !when.isAfter(last.date)) {
      when = last.date.add(const Duration(seconds: 1));
    }

    final kwh = current - prev;
    final record = MeterRecord(
      id: now.millisecondsSinceEpoch.toString(),
      previousReading: prev,
      currentReading: current,
      consumptionKwh: kwh,
      costEgp: ElectricityTariffCalculator.calculateCostEgp(kwh),
      date: when,
      note: note,
      isReset: isReset,
    );

    try {
      // لو مفيش نت الكتابة بتتحفظ محلياً وبتتبعت بعدين، فمش هنستنى كتير
      await _recordsCol
          .doc(record.id)
          .set(record.toMap())
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      // اتحفظت محلياً
    }
    return record;
  }

  // ---------------------------------------------------------------
  // تعديل وحذف القراءات (مع إعادة حساب القراءة المتأثرة والقراءة اللي بعدها)
  // ---------------------------------------------------------------

  /// القراءات مترتبة من الأقدم للأحدث
  List<MeterRecord> _ascending() =>
      [...state.records]..sort((a, b) => a.date.compareTo(b.date));

  /// بتبني القراءة [r] من جديد بناءً على اللي قبلها [pred].
  /// القراءة اللي isReset السابقة ليها 0 والاستهلاك = القراءة نفسها.
  /// لو قراءة عادية بقت أقل من اللي قبلها (مثلاً بعد حذف تصفير) بتتحول isReset.
  MeterRecord _rebuild(
    MeterRecord r,
    MeterRecord? pred, {
    double? current,
    DateTime? date,
    bool replaceNote = false,
    String? note,
  }) {
    final curr = current ?? r.currentReading;
    var reset = r.isReset;
    var prev = reset
        ? 0.0
        : (pred?.currentReading ?? state.settings.startingReading ?? curr);
    if (!reset && curr < prev) {
      reset = true;
      prev = 0.0;
    }
    final kwh = curr - prev;
    return MeterRecord(
      id: r.id,
      previousReading: prev,
      currentReading: curr,
      consumptionKwh: kwh,
      costEgp: ElectricityTariffCalculator.calculateCostEgp(kwh),
      date: date ?? r.date,
      note: replaceNote ? note : r.note,
      isReset: reset,
    );
  }

  Future<void> _commit(WriteBatch batch) async {
    try {
      // لو مفيش نت الكتابة بتتحفظ محلياً وبتتبعت بعدين، فمش هنستنى كتير
      await batch.commit().timeout(const Duration(seconds: 10));
    } on TimeoutException {
      // اتحفظت محلياً
    }
  }

  /// بتعدّل قراءة (القراءة والتاريخ والملاحظة).
  /// بترجّع رسالة خطأ لو التعديل مش منطقي، أو null لو نجح.
  Future<String?> updateRecord(
    String id, {
    required double current,
    required DateTime date,
    String? note,
  }) async {
    if (_uid == null) return 'مفيش مستخدم مسجّل دخول';
    final asc = _ascending();
    final i = asc.indexWhere((r) => r.id == id);
    if (i < 0) return 'القراءة دي مش موجودة';

    final old = asc[i];
    final pred = i > 0 ? asc[i - 1] : null;
    final next = i < asc.length - 1 ? asc[i + 1] : null;

    if (!old.isReset) {
      final floor = pred?.currentReading ?? state.settings.startingReading;
      if (floor != null && current < floor) {
        return 'القراءة لازم تكون أكبر من أو تساوي القراءة اللي قبلها ($floor)';
      }
    }
    if (next != null && !next.isReset && next.currentReading < current) {
      return 'القراءة اللي بعدها (${next.currentReading}) أقل من الرقم ده';
    }

    // نضمن إن الترتيب الزمني بين القراءات يفضل صح
    var when = date;
    if (pred != null && !when.isAfter(pred.date)) {
      when = pred.date.add(const Duration(seconds: 1));
    }
    if (next != null && !when.isBefore(next.date)) {
      when = next.date.subtract(const Duration(seconds: 1));
    }

    final updated = _rebuild(
      old,
      pred,
      current: current,
      date: when,
      replaceNote: true,
      note: note,
    );

    final batch = FirebaseFirestore.instance.batch();
    batch.set(_recordsCol.doc(updated.id), updated.toMap());
    if (next != null) {
      final rebuiltNext = _rebuild(next, updated);
      batch.set(_recordsCol.doc(rebuiltNext.id), rebuiltNext.toMap());
    }
    await _commit(batch);
    return null;
  }

  /// بتحذف قراءة وبتعيد حساب القراءة اللي بعدها
  Future<void> deleteRecord(String id) async {
    if (_uid == null) return;
    final asc = _ascending();
    final i = asc.indexWhere((r) => r.id == id);
    if (i < 0) return;

    final pred = i > 0 ? asc[i - 1] : null;
    final next = i < asc.length - 1 ? asc[i + 1] : null;

    final batch = FirebaseFirestore.instance.batch();
    batch.delete(_recordsCol.doc(id));
    if (next != null) {
      final rebuiltNext = _rebuild(next, pred);
      batch.set(_recordsCol.doc(rebuiltNext.id), rebuiltNext.toMap());
    }
    await _commit(batch);
  }

  Future<void> addAppliance(ApplianceItem item) async {
    if (_uid == null) return;
    await _appliancesCol.doc(item.id).set(item.toMap());
  }

  Future<void> deleteAppliance(String id) async {
    if (_uid == null) return;
    await _appliancesCol.doc(id).delete();
  }

  /// بتمسح كل بيانات المستخدم من Firestore (بتتنادى قبل حذف الحساب).
  /// الـ Batch في Firestore حده 500 عملية، فبنقسّم المسح على دفعات.
  /// وبتمسح الكاش المحلي بتاعه من القرص (`deleteBoxFromDisk`).
  Future<void> deleteAllUserData() async {
    final uid = _uid;
    if (uid == null) return;

    // نوقف الـ listeners الأول عشان عمليات المسح متتكتبش تاني في الكاش
    await _cancelDataSubs();

    try {
      final readings = await _recordsCol.get();
      final appliances = await _appliancesCol.get();

      final refs = <DocumentReference<Map<String, dynamic>>>[
        ...readings.docs.map((d) => d.reference),
        ...appliances.docs.map((d) => d.reference),
      ];

      const chunkSize = 400;
      for (var i = 0; i < refs.length; i += chunkSize) {
        final batch = FirebaseFirestore.instance.batch();
        final end = i + chunkSize > refs.length ? refs.length : i + chunkSize;
        for (final ref in refs.sublist(i, end)) {
          batch.delete(ref);
        }
        await batch.commit();
      }
      // مستند المستخدم في الآخر
      await _userDoc.delete();
    } catch (_) {
      // فشل المسح (مثلاً مفيش نت): نرجّع الاستماع عشان الشاشة تفضل شغالة
      if (!isClosed && _uid == uid) _listenToUserData(uid);
      rethrow;
    }

    await _cache.deleteForUser(uid);
    // بيانات المستخدم اتمسحت: نفضّي الشاشة لحد ما حذف الحساب يرجّعنا لشاشة الدخول
    if (!isClosed && _uid == uid) {
      emit(_emptyState().copyWith(settingsLoaded: true));
    }
  }

  @override
  Future<void> close() async {
    await _authSub?.cancel();
    await _cancelDataSubs();
    await _cache.close();
    return super.close();
  }

  /// توليد اقتراحات ذكية لتعديل ساعات تشغيل الأجهزة لتناسب الميزانية
  List<String> getSmartUsageSuggestions() {
    if (state.appliances.isEmpty) {
      return [
        'أضف أجهزتك الكهربائية للحصول على خطة تشغيل ذكية تناسب ميزانيتك.',
      ];
    }

    final allowedKwh = ElectricityTariffCalculator.maxKwhForBudget(
      state.monthlyBudget,
    );
    final currentKwh = state.totalAppliancesMonthlyKwh;

    if (currentKwh <= allowedKwh) {
      final spareKwh = (allowedKwh - currentKwh).toStringAsFixed(1);
      return [
        'ممتاز! استهلاك أجهزتك الحالي (${currentKwh.toStringAsFixed(1)} ك.و.س) يقع ضمن ميزانيتك (${state.monthlyBudget.toStringAsFixed(0)} ج.م).',
        'لديك هامش أمان متبقٍ يقدر بـ $spareKwh كيلووات/ساعة شهرياً.',
      ];
    }

    double excessKwh = currentKwh - allowedKwh;
    final sorted = [...state.appliances]
      ..sort((a, b) => b.monthlyKwh.compareTo(a.monthlyKwh));

    List<String> tips = [
      'تنبيه: استهلاك أجهزتك المتوقع (${state.totalAppliancesMonthlyCost.toStringAsFixed(1)} ج.م) يتجاوز ميزانيتك بمقدار ${excessKwh.toStringAsFixed(1)} ك.و.س شهرياً.',
    ];

    for (final app in sorted) {
      if (excessKwh <= 0) break;
      final kwPerHour = app.powerWatts / 1000.0;
      if (kwPerHour <= 0) continue;

      final maxReducibleKwh = app.monthlyKwh;
      final kwhToCut = excessKwh > maxReducibleKwh
          ? maxReducibleKwh * 0.5
          : excessKwh;
      final dailyHoursToCut = (kwhToCut / 30.0) / kwPerHour;
      final suggestedHours = (app.dailyHours - dailyHoursToCut).clamp(
        0.5,
        app.dailyHours,
      );

      tips.add(
        '• جهاز "${app.name}" (${app.powerWatts.toInt()} وات): يُنصح بتقليل تشغيله من ${app.dailyHours} ساعة إلى ${suggestedHours.toStringAsFixed(1)} ساعة يومياً لتوفير ${(kwhToCut).toStringAsFixed(1)} ك.و.س.',
      );
      excessKwh -= kwhToCut;
    }

    return tips;
  }
}