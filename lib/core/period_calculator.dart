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

/// استهلاك يوم واحد (تقديري: موزّع بالتساوي بين القراءات)
class DailyPoint {
  final DateTime date;
  final double kwh;

  const DailyPoint({required this.date, required this.kwh});
}

/// المدة اللي بين قراءتين (جوه الدورة الحالية) ومتوسط استهلاكها اليومي
class UsageSegment {
  final DateTime from;
  final DateTime to;
  final double kwh;

  const UsageSegment({required this.from, required this.to, required this.kwh});

  /// عدد الأيام في المدة (بيشمل اليوم الأول والأخير)
  int get days =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays +
      1;

  /// متوسط الاستهلاك اليومي في المدة دي
  double get dailyKwh => days > 0 ? kwh / days : 0.0;
}

/// توزيع استهلاك الدورة الحالية على الأيام
class DailyDistribution {
  /// يوم بيوم من أول الدورة لحد تاريخ آخر قراءة
  final List<DailyPoint> days;

  /// المدة الأعلى في متوسط الاستهلاك اليومي (null لو مفيش استهلاك)
  final UsageSegment? peak;

  const DailyDistribution({required this.days, this.peak});

  static const empty = DailyDistribution(days: []);

  bool get isEmpty => days.isEmpty;
}

/// تنبيه قرب الانتقال لشريحة أعلى
class TierAlert {
  /// حد الشريحة الحالية (بعده بتبدأ الشريحة الأغلى)
  final double limitKwh;

  /// المتبقي من استهلاك الدورة لحد الحد ده (0 لو واقف عليه)
  final double remainingKwh;

  /// true لو التنبيه بسبب إن التوقع هيعدّي الحد (مش لأن المتبقي قليل دلوقتي)
  final bool isProjected;

  /// توقع استهلاك آخر الدورة
  final double projectedKwh;

  const TierAlert({
    required this.limitKwh,
    required this.remainingKwh,
    required this.isProjected,
    required this.projectedKwh,
  });

  String get message {
    if (isProjected) {
      return 'بالمعدل ده هتعدّي حد الشريحة (${limitKwh.toStringAsFixed(0)} ك.و.س) '
          'قبل آخر الدورة (التوقع ${projectedKwh.toStringAsFixed(1)} ك.و.س)، '
          'خفف الأحمال لو تقدر';
    }
    if (remainingKwh <= 0) {
      return 'أنت على الحد الأقصى للشريحة، وأي زيادة هتنقلك لشريحة أعلى، '
          'خفف الأحمال لو تقدر';
    }
    return 'فاضلك ${remainingKwh.toStringAsFixed(1)} ك.و.س وتدخل شريحة أعلى، '
        'خفف الأحمال لو تقدر';
  }
}

/// قفزة في الاستهلاك: متوسط يومي أعلى بكتير من المعتاد
class SpikeInfo {
  /// القراءة اللي ظهرت فيها القفزة
  final MeterRecord record;

  /// متوسط الاستهلاك اليومي بين القراءة دي واللي قبلها
  final double dailyKwh;

  /// المتوسط اليومي المعتاد (من آخر القراءات اللي قبلها)
  final double baselineDailyKwh;

  const SpikeInfo({
    required this.record,
    required this.dailyKwh,
    required this.baselineDailyKwh,
  });

  /// القفزة كام مرة قد المعتاد
  double get ratio => baselineDailyKwh > 0 ? dailyKwh / baselineDailyKwh : 0.0;
}

/// دوال نقية (من غير Firebase ولا UI) لحسابات الدورة
class PeriodCalculator {
  /// الاستهلاك اليومي لازم يعدّي المعتاد بالمعامل ده عشان نعتبره قفزة
  static const double spikeRatio = 1.5;

  /// أقل متوسط يومي (ك.و.س) نعتبره قفزة، عشان الفروق الصغيرة في الاستهلاك
  /// المنخفض متطلّعش تنبيه من غير داعي
  static const double spikeMinDailyKwh = 1.0;

  /// عدد القراءات السابقة اللي بنحسب منها الاستهلاك المعتاد
  static const int spikeBaselineReadings = 3;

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

  /// بتوزّع استهلاك الدورة الحالية على الأيام.
  ///
  /// استهلاك كل قراءة بيتوزّع بالتساوي على الأيام من اليوم اللي بعد القراءة
  /// اللي قبلها لحد يوم القراءة نفسها (بس الأيام اللي جوه الدورة الحالية،
  /// فمجموع الأيام = استهلاك الدورة). القراءة الأولى خالص (من غير قراءة قبلها)
  /// مش معروف بدأ منين استهلاكها، فمش بتتوزّع.
  ///
  /// الأيام بتتعرض من أول الدورة لحد تاريخ آخر قراءة.
  static DailyDistribution dailyDistribution({
    required List<MeterRecord> records,
    required UserSettings settings,
    required DateTime now,
  }) {
    final summary = summarize(records: records, settings: settings, now: now);
    if (!summary.hasReadings) return DailyDistribution.empty;

    final start = summary.start;
    final amounts = List<double>.filled(summary.daysPassed, 0.0);
    final segments = <UsageSegment>[];

    final asc = [...records]..sort((a, b) => a.date.compareTo(b.date));
    for (var i = 1; i < asc.length; i++) {
      final r = asc[i];
      final to = _dateOnly(r.date);
      if (to.isBefore(start) || !to.isBefore(summary.nextStart)) continue;
      if (r.consumptionKwh <= 0) continue;

      final prev = _dateOnly(asc[i - 1].date);
      var from = DateTime(prev.year, prev.month, prev.day + 1);
      if (from.isAfter(to)) from = to; // أكتر من قراءة في نفس اليوم
      if (from.isBefore(start)) from = start;

      final n = _daysBetween(from, to) + 1;
      final perDay = r.consumptionKwh / n;
      final offset = _daysBetween(start, from);
      for (var k = 0; k < n; k++) {
        final idx = offset + k;
        if (idx >= 0 && idx < amounts.length) amounts[idx] += perDay;
      }
      segments.add(UsageSegment(from: from, to: to, kwh: r.consumptionKwh));
    }

    UsageSegment? peak;
    for (final s in segments) {
      if (peak == null || s.dailyKwh > peak.dailyKwh) peak = s;
    }

    return DailyDistribution(
      days: [
        for (var i = 0; i < amounts.length; i++)
          DailyPoint(
            date: DateTime(start.year, start.month, start.day + i),
            kwh: amounts[i],
          ),
      ],
      peak: peak,
    );
  }

  /// عدد أيام الفترة بين قراءتين (بحد أدنى يوم، عشان قراءتين في نفس اليوم)
  static double _intervalDays(MeterRecord prev, MeterRecord r) {
    final d = _daysBetween(prev.date, r.date);
    return d < 1 ? 1.0 : d.toDouble();
  }

  /// بتشوف لو القراءة [recordId] فيها قفزة في الاستهلاك.
  ///
  /// بنقارن المتوسط اليومي بين القراءة واللي قبلها بالمتوسط اليومي لآخر
  /// [spikeBaselineReadings] قراءات قبلها. لو أعلى من [spikeRatio] مرة
  /// (وأعلى من [spikeMinDailyKwh]) بنرجّع [SpikeInfo].
  ///
  /// بترجّع null لو مفيش قراءات كفاية للمقارنة (محتاجين قراءتين قبلها على
  /// الأقل)، أو القراءة نفسها تصفير/تغيير عداد (استهلاكها مش قابل للمقارنة).
  /// القراءات اللي isReset مش بتدخل في حساب المعتاد.
  static SpikeInfo? detectSpike({
    required List<MeterRecord> records,
    required String recordId,
  }) {
    final asc = [...records]..sort((a, b) => a.date.compareTo(b.date));
    final i = asc.indexWhere((r) => r.id == recordId);
    if (i < 2) return null;

    final r = asc[i];
    if (r.isReset || r.consumptionKwh <= 0) return null;
    final daily = r.consumptionKwh / _intervalDays(asc[i - 1], r);

    var baseKwh = 0.0;
    var baseDays = 0.0;
    var used = 0;
    for (var j = i - 1; j >= 1 && used < spikeBaselineReadings; j--) {
      final b = asc[j];
      if (b.isReset) continue;
      baseKwh += b.consumptionKwh;
      baseDays += _intervalDays(asc[j - 1], b);
      used++;
    }
    if (baseDays <= 0 || baseKwh <= 0) return null;

    final baseline = baseKwh / baseDays;
    if (daily < spikeMinDailyKwh || daily < baseline * spikeRatio) return null;

    return SpikeInfo(record: r, dailyKwh: daily, baselineDailyKwh: baseline);
  }

  /// نفس [detectSpike] بس لآخر قراءة مسجّلة (null لو مفيش قراءات)
  static SpikeInfo? detectLatestSpike(List<MeterRecord> records) {
    if (records.isEmpty) return null;
    final latest = records.reduce((a, b) => a.date.isAfter(b.date) ? a : b);
    return detectSpike(records: records, recordId: latest.id);
  }

  /// بتشوف لو لازم ننبّه المستخدم إنه قرّب من الشريحة الأعلى.
  ///
  /// التنبيه بيظهر لو:
  /// 1) `alertTierEnabled` شغّال، وفي استهلاك مسجّل في الدورة، و
  /// 2) المتبقي لحد الشريحة الجاية <= `alertTierThresholdKwh`، أو
  /// 3) التوقع لآخر الدورة هيعدّي حد الشريحة (بعد [minDaysForReliableProjection]
  ///    يوم من الدورة بس، عشان التوقع في أول الأيام مش دقيق).
  ///
  /// في الشريحة الأخيرة (مفيش شريحة بعدها) بترجّع null.
  static TierAlert? tierAlert({
    required PeriodSummary summary,
    required UserSettings settings,
  }) {
    if (!settings.alertTierEnabled || !summary.hasReadings) return null;

    final kwh = summary.consumptionKwh;
    if (kwh <= 0) return null;

    final limit = ElectricityTariffCalculator.nextTierLimit(kwh);
    if (limit == null) return null;

    final remaining = (limit - kwh).clamp(0.0, limit).toDouble();
    final projected = summary.projectedKwh;

    if (remaining <= settings.alertTierThresholdKwh) {
      return TierAlert(
        limitKwh: limit,
        remainingKwh: remaining,
        isProjected: false,
        projectedKwh: projected,
      );
    }
    if (summary.daysPassed >= minDaysForReliableProjection &&
        projected > limit) {
      return TierAlert(
        limitKwh: limit,
        remainingKwh: remaining,
        isProjected: true,
        projectedKwh: projected,
      );
    }
    return null;
  }
}