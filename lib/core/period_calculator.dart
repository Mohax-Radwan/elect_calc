import '../models/app_models.dart';

/// ملخص الدورة الحالية (من بداية الدورة لحد آخر قراءة مسجّلة فيها)
class PeriodSummary {
  /// أول يوم في الدورة
  final DateTime start;

  /// أول يوم في الدورة الجاية (مش داخل في الدورة دي)
  final DateTime nextStart;

  /// عدد أيام الدورة كلها
  final int totalDays;

  /// الأيام اللي عدّت لحد آخر قراءة في الدورة (من 1 لـ totalDays)
  final int daysPassed;

  /// استهلاك الدورة بالك.و.س
  final double consumptionKwh;

  /// في قراءة واحدة على الأقل مسجّلة في الدورة دي؟
  final bool hasReadings;

  /// تاريخ آخر قراءة في الدورة (null لو مفيش)
  final DateTime? lastReadingDate;

  const PeriodSummary({
    required this.start,
    required this.nextStart,
    required this.totalDays,
    required this.daysPassed,
    required this.consumptionKwh,
    required this.hasReadings,
    this.lastReadingDate,
  });

  /// متوسط الاستهلاك اليومي
  double get dailyAverageKwh =>
      hasReadings && daysPassed > 0 ? consumptionKwh / daysPassed : 0.0;

  /// توقع الاستهلاك لآخر الدورة لو كمّل بنفس المعدل
  double get projectedKwh => dailyAverageKwh * totalDays;
}

/// دوال نقية (من غير Firebase ولا UI) لحسابات الدورة
class PeriodCalculator {
  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// عدد الأيام بين تاريخين (بالتاريخ بس، من غير تأثير التوقيت الصيفي)
  static int _daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day)
          .difference(DateTime.utc(a.year, a.month, a.day))
          .inDays;

  /// بداية الدورة اللي [today] واقع فيها
  static DateTime periodStartFor(DateTime today, int cycleDay) {
    final day = cycleDay.clamp(1, 28).toInt();
    final t = _dateOnly(today);
    return t.day >= day
        ? DateTime(t.year, t.month, day)
        : DateTime(t.year, t.month - 1, day); // DateTime بيظبط الشهر 0 لديسمبر
  }

  /// بداية الدورة اللي بعد دورة بدايتها [start]
  static DateTime nextPeriodStart(DateTime start, int cycleDay) =>
      DateTime(start.year, start.month + 1, cycleDay.clamp(1, 28).toInt());

  /// بتحسب ملخص الدورة الحالية.
  ///
  /// استهلاك الدورة = آخر قراءة في الدورة − قراءة البداية، وقراءة البداية هي:
  /// 1) آخر قراءة مسجّلة قبل بداية الدورة، أو
  /// 2) startingReading من الإعدادات، أو
  /// 3) القراءة السابقة لأقدم قراءة في الدورة (لو مفيش غير كده)
  ///
  /// الأيام اللي عدّت بتتحسب لحد تاريخ آخر قراءة (مش النهارده)
  /// عشان المتوسط اليومي ميقلش لو المستخدم نسي يسجل قراءة.
  static PeriodSummary summarize({
    required List<MeterRecord> records,
    required UserSettings settings,
    required DateTime now,
  }) {
    final cycleDay = settings.billingCycleDay;
    final today = _dateOnly(now);
    final start = periodStartFor(today, cycleDay);
    final next = nextPeriodStart(start, cycleDay);
    final totalDays = _daysBetween(start, next);

    final sorted = [...records]..sort((a, b) => a.date.compareTo(b.date));
    final before = sorted
        .where((r) => _dateOnly(r.date).isBefore(start))
        .toList();
    final inPeriod = sorted.where((r) {
      final d = _dateOnly(r.date);
      return !d.isBefore(start) && d.isBefore(next);
    }).toList();

    if (inPeriod.isEmpty) {
      return PeriodSummary(
        start: start,
        nextStart: next,
        totalDays: totalDays,
        daysPassed: (_daysBetween(start, today) + 1).clamp(1, totalDays).toInt(),
        consumptionKwh: 0.0,
        hasReadings: false,
      );
    }

    final latest = inPeriod.last;
    final baseline = before.isNotEmpty
        ? before.last.currentReading
        : (settings.startingReading ?? inPeriod.first.previousReading);

    final kwh = latest.currentReading - baseline;
    final lastDate = _dateOnly(latest.date);

    return PeriodSummary(
      start: start,
      nextStart: next,
      totalDays: totalDays,
      daysPassed: (_daysBetween(start, lastDate) + 1).clamp(1, totalDays).toInt(),
      consumptionKwh: kwh > 0 ? kwh : 0.0,
      hasReadings: true,
      lastReadingDate: lastDate,
    );
  }
}