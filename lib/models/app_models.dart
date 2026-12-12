import 'dart:convert';
import 'package:hive_ce/hive.dart';

// بيتولّد بـ: dart run build_runner build --delete-conflicting-outputs
part 'app_models.g.dart';

// تحذير (Hive): أرقام الـ typeId وأرقام @HiveField متتغيّرش أبدًا بعد ما
// التطبيق يتنزّل على أجهزة، وإلا البيانات المخزّنة هتتقري غلط. لو ضفت حقل
// جديد خد رقم جديد (مش مستخدم قبل كده) وحط له قيمة افتراضية في الكونستركتور.
// ومتمسحش رقم حقل قديم. سيبه محجوز.

@HiveType(typeId: 0)
class MeterRecord {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final double previousReading;
  @HiveField(2)
  final double currentReading;
  @HiveField(3)
  final double consumptionKwh;
  @HiveField(4)
  final double costEgp;
  @HiveField(5)
  final DateTime date;
  @HiveField(6)
  final String? note;

  /// true لو القراءة دي بعد تصفير أو تغيير عداد (الاستهلاك محسوب من الصفر،
  /// و previousReading بيتخزن 0)
  @HiveField(7)
  final bool isReset;

  MeterRecord({
    required this.id,
    required this.previousReading,
    required this.currentReading,
    required this.consumptionKwh,
    required this.costEgp,
    required this.date,
    this.note,
    this.isReset = false,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'previousReading': previousReading,
    'currentReading': currentReading,
    'consumptionKwh': consumptionKwh,
    'costEgp': costEgp,
    'date': date.toIso8601String(),
    if (note != null) 'note': note,
    if (isReset) 'isReset': true,
  };

  factory MeterRecord.fromMap(Map<String, dynamic> map) => MeterRecord(
    id: map['id'],
    previousReading: (map['previousReading'] as num).toDouble(),
    currentReading: (map['currentReading'] as num).toDouble(),
    consumptionKwh: (map['consumptionKwh'] as num).toDouble(),
    costEgp: (map['costEgp'] as num).toDouble(),
    date: DateTime.parse(map['date']),
    note: map['note'] as String?,
    isReset: map['isReset'] as bool? ?? false,
  );

  String toJson() => json.encode(toMap());
  factory MeterRecord.fromJson(String source) =>
      MeterRecord.fromMap(json.decode(source));
}

@HiveType(typeId: 1)
class ApplianceItem {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String name;
  @HiveField(2)
  final double powerWatts;
  @HiveField(3)
  final double voltage;
  @HiveField(4)
  final double dailyHours;

  ApplianceItem({
    required this.id,
    required this.name,
    required this.powerWatts,
    required this.voltage,
    required this.dailyHours,
  });

  double get currentAmps => voltage > 0 ? powerWatts / voltage : 0;
  double get dailyKwh => (powerWatts * dailyHours) / 1000.0;
  double get monthlyKwh => dailyKwh * 30.0;

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'powerWatts': powerWatts,
    'voltage': voltage,
    'dailyHours': dailyHours,
  };

  factory ApplianceItem.fromMap(Map<String, dynamic> map) => ApplianceItem(
    id: map['id'],
    name: map['name'],
    powerWatts: (map['powerWatts'] as num).toDouble(),
    voltage: (map['voltage'] as num).toDouble(),
    dailyHours: (map['dailyHours'] as num).toDouble(),
  );

  String toJson() => json.encode(toMap());
  factory ApplianceItem.fromJson(String source) =>
      ApplianceItem.fromMap(json.decode(source));
}

/// إعدادات المستخدم (بتتخزن في users/{uid} تحت حقل settings)
@HiveType(typeId: 2)
class UserSettings {
  /// يوم بداية دورة الحساب (1 - 28)
  @HiveField(0)
  final int billingCycleDay;

  /// قراءة العداد وقت بداية استخدام الأبليكيشن (اختيارية)
  @HiveField(1)
  final double? startingReading;

  /// تنبيه قبل الانتقال للشريحة الأعلى
  @HiveField(2)
  final bool alertTierEnabled;

  /// التنبيه يظهر لما يتبقى أقل من الرقم ده (ك.و.س) على الشريحة الجاية
  @HiveField(3)
  final double alertTierThresholdKwh;

  /// تذكير بتسجيل القراءة
  @HiveField(4)
  final bool reminderEnabled;

  /// خلّص شاشة الإعدادات الأولية ولا لأ
  @HiveField(5)
  final bool onboardingDone;

  const UserSettings({
    this.billingCycleDay = 1,
    this.startingReading,
    this.alertTierEnabled = true,
    this.alertTierThresholdKwh = 20,
    this.reminderEnabled = false,
    this.onboardingDone = false,
  });

  UserSettings copyWith({
    int? billingCycleDay,
    double? startingReading,
    bool clearStartingReading = false,
    bool? alertTierEnabled,
    double? alertTierThresholdKwh,
    bool? reminderEnabled,
    bool? onboardingDone,
  }) {
    return UserSettings(
      billingCycleDay: billingCycleDay ?? this.billingCycleDay,
      startingReading: clearStartingReading
          ? null
          : (startingReading ?? this.startingReading),
      alertTierEnabled: alertTierEnabled ?? this.alertTierEnabled,
      alertTierThresholdKwh:
          alertTierThresholdKwh ?? this.alertTierThresholdKwh,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      onboardingDone: onboardingDone ?? this.onboardingDone,
    );
  }

  Map<String, dynamic> toMap() => {
    'billingCycleDay': billingCycleDay,
    // بنكتبها حتى لو null عشان لو اتمسحت تتمسح من Firestore كمان
    'startingReading': startingReading,
    'alertTierEnabled': alertTierEnabled,
    'alertTierThresholdKwh': alertTierThresholdKwh,
    'reminderEnabled': reminderEnabled,
    'onboardingDone': onboardingDone,
  };

  /// بتقبل null أو map ناقص، وبترجع قيم افتراضية آمنة
  factory UserSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const UserSettings();
    return UserSettings(
      billingCycleDay: ((map['billingCycleDay'] as num?)?.toInt() ?? 1)
          .clamp(1, 28)
          .toInt(),
      startingReading: (map['startingReading'] as num?)?.toDouble(),
      alertTierEnabled: map['alertTierEnabled'] as bool? ?? true,
      alertTierThresholdKwh:
          (map['alertTierThresholdKwh'] as num?)?.toDouble() ?? 20,
      reminderEnabled: map['reminderEnabled'] as bool? ?? false,
      onboardingDone: map['onboardingDone'] as bool? ?? false,
    );
  }
}

class TariffBreakdown {
  final double totalCostEgp;
  final String tierName;
  final double? remainingToNextTier;
  final String? nextTierName;
  final List<String> details;

  TariffBreakdown({
    required this.totalCostEgp,
    required this.tierName,
    this.remainingToNextTier,
    this.nextTierName,
    required this.details,
  });
}

class ElectricityTariffCalculator {
  /// الحدود القصوى للشرائح من الأولى للسادسة (السابعة مفتوحة)
  static const List<double> tierLimits = [50, 100, 200, 350, 650, 1000];

  /// بترجع الحد الأقصى للشريحة اللي واقف فيها [kwh] (يعني بداية الشريحة الجاية)،
  /// أو null لو في الشريحة السابعة الأخيرة.
  static double? nextTierLimit(double kwh) {
    for (final limit in tierLimits) {
      if (kwh <= limit) return limit;
    }
    return null;
  }

  /// حساب التكلفة مع إرجاع اسم الشريحة وتفاصيل الحساب لكل شريحة
  static TariffBreakdown calculateDetailedBreakdown(double kwh) {
    if (kwh <= 0) {
      return TariffBreakdown(
        totalCostEgp: 0.0,
        tierName: 'لا يوجد استهلاك',
        details: [],
      );
    }

    if (kwh <= 50) {
      final part1 = kwh * 0.68;
      final total = part1 + 2.0;
      return TariffBreakdown(
        totalCostEgp: double.parse(total.toStringAsFixed(2)),
        tierName: 'الشريحة الأولى (0 - 50 ك.و.س)',
        remainingToNextTier: double.parse((50 - kwh).toStringAsFixed(1)),
        nextTierName: 'الشريحة الثانية',
        details: [
          '${kwh.toStringAsFixed(1)} ك.و.س × 0.68 ج.م = ${part1.toStringAsFixed(2)} ج.م',
          'مقابل خدمة العملاء = 2.00 ج.م',
        ],
      );
    } else if (kwh <= 100) {
      final part1 = 50 * 0.68;
      final part2 = (kwh - 50) * 0.78;
      final total = part1 + part2 + 2.0;
      return TariffBreakdown(
        totalCostEgp: double.parse(total.toStringAsFixed(2)),
        tierName: 'الشريحة الثانية (51 - 100 ك.و.س)',
        remainingToNextTier: double.parse((100 - kwh).toStringAsFixed(1)),
        nextTierName: 'الشريحة الثالثة',
        details: [
          'أول 50 ك.و.س × 0.68 ج.م = 34.00 ج.م',
          '${(kwh - 50).toStringAsFixed(1)} ك.و.س التالية × 0.78 ج.م = ${part2.toStringAsFixed(2)} ج.م',
          'مقابل خدمة العملاء = 2.00 ج.م',
        ],
      );
    } else if (kwh <= 200) {
      final part1 = kwh * 0.95;
      final total = part1 + 6.0;
      return TariffBreakdown(
        totalCostEgp: double.parse(total.toStringAsFixed(2)),
        tierName: 'الشريحة الثالثة (101 - 200 ك.و.س)',
        remainingToNextTier: double.parse((200 - kwh).toStringAsFixed(1)),
        nextTierName: 'الشريحة الرابعة',
        details: [
          '${kwh.toStringAsFixed(1)} ك.و.س × 0.95 ج.م = ${part1.toStringAsFixed(2)} ج.م',
          'مقابل خدمة العملاء = 6.00 ج.م',
        ],
      );
    } else if (kwh <= 350) {
      final part1 = 200 * 0.95;
      final part2 = (kwh - 200) * 1.55;
      final total = part1 + part2 + 11.0;
      return TariffBreakdown(
        totalCostEgp: double.parse(total.toStringAsFixed(2)),
        tierName: 'الشريحة الرابعة (201 - 350 ك.و.س)',
        remainingToNextTier: double.parse((350 - kwh).toStringAsFixed(1)),
        nextTierName: 'الشريحة الخامسة',
        details: [
          'أول 200 ك.و.س × 0.95 ج.م = 190.00 ج.م',
          '${(kwh - 200).toStringAsFixed(1)} ك.و.س التالية × 1.55 ج.م = ${part2.toStringAsFixed(2)} ج.م',
          'مقابل خدمة العملاء = 11.00 ج.م',
        ],
      );
    } else if (kwh <= 650) {
      final part1 = 200 * 0.95;
      final part2 = 150 * 1.55;
      final part3 = (kwh - 350) * 1.95;
      final total = part1 + part2 + part3 + 15.0;
      return TariffBreakdown(
        totalCostEgp: double.parse(total.toStringAsFixed(2)),
        tierName: 'الشريحة الخامسة (351 - 650 ك.و.س)',
        remainingToNextTier: double.parse((650 - kwh).toStringAsFixed(1)),
        nextTierName: 'الشريحة السادسة',
        details: [
          'أول 200 ك.و.س × 0.95 ج.م = 190.00 ج.م',
          '150 ك.و.س التالية × 1.55 ج.م = 232.50 ج.م',
          '${(kwh - 350).toStringAsFixed(1)} ك.و.س التالية × 1.95 ج.م = ${part3.toStringAsFixed(2)} ج.م',
          'مقابل خدمة العملاء = 15.00 ج.م',
        ],
      );
    } else if (kwh <= 1000) {
      final part1 = kwh * 2.10;
      final total = part1 + 25.0;
      return TariffBreakdown(
        totalCostEgp: double.parse(total.toStringAsFixed(2)),
        tierName: 'الشريحة السادسة (651 - 1000 ك.و.س)',
        remainingToNextTier: double.parse((1000 - kwh).toStringAsFixed(1)),
        nextTierName: 'الشريحة السابعة',
        details: [
          '${kwh.toStringAsFixed(1)} ك.و.س × 2.10 ج.م = ${part1.toStringAsFixed(2)} ج.م',
          'مقابل خدمة العملاء = 25.00 ج.م',
        ],
      );
    } else {
      final part1 = kwh * 2.23;
      final total = part1 + 40.0;
      return TariffBreakdown(
        totalCostEgp: double.parse(total.toStringAsFixed(2)),
        tierName: 'الشريحة السابعة (أكثر من 1000 ك.و.س)',
        details: [
          '${kwh.toStringAsFixed(1)} ك.و.س × 2.23 ج.م = ${part1.toStringAsFixed(2)} ج.م',
          'مقابل خدمة العملاء = 40.00 ج.م',
        ],
      );
    }
  }

  static double calculateCostEgp(double kwh) =>
      calculateDetailedBreakdown(kwh).totalCostEgp;

  static double maxKwhForBudget(double budgetEgp) {
    if (budgetEgp <= 5) return 0;
    double low = 0;
    double high = 5000;
    for (int i = 0; i < 40; i++) {
      double mid = (low + high) / 2;
      if (calculateCostEgp(mid) <= budgetEgp) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return double.parse(low.toStringAsFixed(1));
  }
}