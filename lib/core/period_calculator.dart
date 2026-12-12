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

/// إجمالي دورة واحدة (بنستخدمه في المقارنة والرسم البياني)
class PeriodTotal {
  /// أول يوم في الدورة
  final DateTime start;

  /// أول يوم في الدورة الجاية (مش داخل في الدورة دي)
  final DateTime nextStart;

  /// عدد أيام الدورة
  final int totalDays;

  /// مجموع استهلاك قراءات الدورة بالك.و.س
  final double consumptionKwh;

  /// تكلفة الاستهلاك ده بنظام الشرائح
  final double costEgp;

  /// في قراءة واحدة على الأقل مسجّلة في الدورة دي؟
  final bool hasReadings;

  /// هل دي الدورة الحالية (لسه مخلصتش)؟
  final bool isCurrent;

  const PeriodTotal({
    required this.start,
    required this.nextStart,
    required this.totalDays,
    required this.consumptionKwh,
    required this.costEgp,
    required this.hasReadings,
    required this.isCurrent,
  });

  /// آخر يوم في الدورة
  DateTime get end =>
      DateTime(nextStart.year, nextStart.month, nextStart.day - 1);
}

/// مقارنة الدورة الحالية (بالتوقع لآخرها) مع الدورة اللي قبلها
class PeriodComparison {
  /// الدورة السابقة
  final PeriodTotal previous;

  /// الأيام اللي عدّت من الدورة الحالية (لحد آخر قراءة)
  final int daysPassed;

  /// استهلاك الدورة الحالية لحد دلوقتي
  final double currentKwhSoFar;

  /// توقع استهلاك الدورة الحالية لآخرها
  final double projectedKwh;

  /// توقع تكلفة الدورة الحالية لآخرها
  final double projectedCostEgp;

  const PeriodComparison({
    required this.previous,
    required this.daysPassed,
    required this.currentKwhSoFar,
    required this.projectedKwh,
    required this.projectedCostEgp,
  });

  /// الفرق بالك.و.س (موجب = زيادة)
  double get diffKwh => projectedKwh - previous.consumptionKwh;

  /// الفرق بالجنيه (موجب = زيادة)
  double get diffCostEgp => projectedCostEgp - previous.costEgp;

  /// النسبة المئوية للفرق (null لو الدورة السابقة استهلاكها صفر)
  double? get diffPercent => previous.consumptionKwh > 0
      ? diffKwh / previous.consumptionKwh * 100
      : null;

  /// التوقع بيبقى مش دقيق في أول أيام الدورة
  bool get isEarlyEstimate =>
      daysPassed < PeriodCalculator.minDaysForReliableProjection;
}

/// دوال نقية (من غير Firebase ولا UI) لحسابات الدورة
class PeriodCalculator {
  /// أقل عدد أيام عشان نعتبر التوقع موثوق (قبلها بنعرض تنبيه إنه تقريبي)
  static const int minDaysForReliableProjection = 7;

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
  /// استهلاك الدورة = مجموع `consumptionKwh` لقراءات الدورة. كل قراءة
  /// استهلاكها محسوب من اللي قبلها (أو من الصفر لو isReset)، فالتصفير
  /// وتغيير العداد بيتحسبوا صح.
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
    final kwh = inPeriod.fold<double>(0.0, (sum, r) => sum + r.consumptionKwh);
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

  /// بتجمّع القراءات في دورات (حسب `billingCycleDay`) من دورة أول قراءة
  /// لحد الدورة الحالية، مترتبة من الأقدم للأحدث. آخر عنصر دايمًا هو الدورة
  /// الحالية. الدورات اللي مفيهاش قراءات بتتحسب باستهلاك صفر و `hasReadings = false`.
  static List<PeriodTotal> history({
    required List<MeterRecord> records,
    required UserSettings settings,
    required DateTime now,
  }) {
    final cycleDay = settings.billingCycleDay;
    final currentStart = periodStartFor(_dateOnly(now), cycleDay);

    var start = currentStart;
    if (records.isNotEmpty) {
      final earliest = records
          .map((r) => _dateOnly(r.date))
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final earliestStart = periodStartFor(earliest, cycleDay);
      if (earliestStart.isBefore(currentStart)) start = earliestStart;
    }

    final result = <PeriodTotal>[];
    while (!start.isAfter(currentStart)) {
      final next = nextPeriodStart(start, cycleDay);

      var kwh = 0.0;
      var hasReadings = false;
      for (final r in records) {
        final d = _dateOnly(r.date);
        if (!d.isBefore(start) && d.isBefore(next)) {
          kwh += r.consumptionKwh;
          hasReadings = true;
        }
      }
      if (kwh < 0) kwh = 0.0;

      result.add(
        PeriodTotal(
          start: start,
          nextStart: next,
          totalDays: _daysBetween(start, next),
          consumptionKwh: kwh,
          costEgp: ElectricityTariffCalculator.calculateCostEgp(kwh),
          hasReadings: hasReadings,
          isCurrent: start == currentStart,
        ),
      );
      start = next;
    }
    return result;
  }

  /// بتقارن توقع الدورة الحالية بالدورة اللي قبلها.
  ///
  /// بنقارن بالتوقع (مش بالاستهلاك لحد دلوقتي) لأن الدورة الحالية لسه ماخلصتش،
  /// فمقارنتها بدورة كاملة كانت هتطلّع إن الاستهلاك قل دايمًا.
  ///
  /// بترجّع null لو مفيش قراءات في الدورة الحالية، أو الدورة السابقة
  /// مفيهاش استهلاك نقارن بيه.
  static PeriodComparison? compareWithPrevious({
    required List<PeriodTotal> history,
    required PeriodSummary summary,
  }) {
    if (history.length < 2 || !summary.hasReadings) return null;

    final previous = history[history.length - 2];
    if (!previous.hasReadings || previous.consumptionKwh <= 0) return null;

    final projected = summary.projectedKwh;
    return PeriodComparison(
      previous: previous,
      daysPassed: summary.daysPassed,
      currentKwhSoFar: summary.consumptionKwh,
      projectedKwh: projected,
      projectedCostEgp: ElectricityTariffCalculator.calculateCostEgp(projected),
    );
  }
}