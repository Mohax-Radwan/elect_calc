import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../core/period_calculator.dart';
import '../cubit/electricity_cubit.dart';
import '../models/app_models.dart';

/// أقصى عدد دورات بنعرضها في الـ Bar Chart (الأحدث)
const int _maxPeriodsInChart = 6;

class ChartsAndBudgetScreen extends StatelessWidget {
  const ChartsAndBudgetScreen({super.key});

  void _showEditBudgetDialog(BuildContext context, double currentBudget) {
    final controller = TextEditingController(
      text: currentBudget.toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تحديد الميزانية الشهرية (جنيه)'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'الحد الأقصى للميزانية (EGP)',
            border: OutlineInputBorder(),
            suffixText: 'ج.م',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final val = double.tryParse(controller.text);
              if (val != null && val > 0) {
                context.read<ElectricityCubit>().updateBudget(val);
                Navigator.pop(ctx);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الميزانية والتحليلات')),
      body: BlocBuilder<ElectricityCubit, ElectricityState>(
        builder: (context, state) {
          final budget = state.monthlyBudget;
          final spent = state.periodCost;
          final remaining = (budget - spent).clamp(0.0, budget);
          final ratio = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
          final isOverBudget = spent > budget;
          final allowedKwh = ElectricityTariffCalculator.maxKwhForBudget(
            budget,
          );

          // ---- الميزانية على التوقع (الخطوة 11) ----
          final periodSummary = state.periodSummary;
          final showProjection = periodSummary.hasReadings;
          final projectedCost = state.projectedCost;
          final projectedOver = projectedCost > budget;
          final isEarlyProjection =
              periodSummary.daysPassed <
              PeriodCalculator.minDaysForReliableProjection;

          // ---- بيانات الدورات (الخطوة 9) ----
          final history = PeriodCalculator.history(
            records: state.records,
            settings: state.settings,
            now: DateTime.now(),
          );
          final comparison = PeriodCalculator.compareWithPrevious(
            history: history,
            summary: state.periodSummary,
          );
          final shownPeriods = history.length > _maxPeriodsInChart
              ? history.sublist(history.length - _maxPeriodsInChart)
              : history;

          // ---- توزيع الاستهلاك اليومي (الخطوة 10) ----
          final daily = PeriodCalculator.dailyDistribution(
            records: state.records,
            settings: state.settings,
            now: DateTime.now(),
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // بطاقة تتبع الميزانية (الميزة 5)
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'خطة الميزانية الشهرية',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.teal),
                            onPressed: () =>
                                _showEditBudgetDialog(context, budget),
                          ),
                        ],
                      ),
                      Text(
                        'الحد المستهدف: ${budget.toStringAsFixed(0)} ج.م (يكفي حتى ~$allowedKwh ك.و.س)',
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 14,
                          backgroundColor: Colors.grey.shade200,
                          color: isOverBudget
                              ? Colors.red
                              : (ratio > 0.8 ? Colors.orange : Colors.teal),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'المستهلك: ${spent.toStringAsFixed(1)} ج.م',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isOverBudget ? Colors.red : Colors.black87,
                            ),
                          ),
                          Text(
                            isOverBudget
                                ? 'تجاوزت الميزانية بـ ${(spent - budget).toStringAsFixed(1)} ج.م!'
                                : 'المتبقي: ${remaining.toStringAsFixed(1)} ج.م',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: isOverBudget ? Colors.red : Colors.teal,
                            ),
                          ),
                        ],
                      ),
                      if (showProjection) ...[
                        const Divider(height: 24),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.trending_up,
                              size: 20,
                              color: projectedOver ? Colors.red : Colors.teal,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'بالمعدل ده هتوصل لـ ${projectedCost.toStringAsFixed(1)} ج.م آخر الدورة'
                                '${projectedOver ? ' (أعلى من الميزانية بـ ${(projectedCost - budget).toStringAsFixed(1)} ج.م)' : ' (في حدود الميزانية)'}',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  height: 1.4,
                                  color: projectedOver
                                      ? Colors.red
                                      : Colors.teal,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (isEarlyProjection) ...[
                          const SizedBox(height: 6),
                          Text(
                            'التوقع لسه تقريبي لأن الدورة في أولها '
                            '(${periodSummary.daysPassed} يوم بس).',
                            style: TextStyle(
                              color: Colors.orange.shade800,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // مقارنة الدورة الحالية بالسابقة (الخطوة 9)
              _ComparisonCard(comparison: comparison),
              const SizedBox(height: 20),

              // الرسم الدائري Pie Chart (الميزة 4)
              const Text(
                'توزيع الميزانية',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    height: 220,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 3,
                        centerSpaceRadius: 40,
                        sections: [
                          PieChartSectionData(
                            value: spent > 0 ? spent : 0.01,
                            title: 'المستهلك\n${spent.toStringAsFixed(0)} ج.م',
                            color: isOverBudget ? Colors.red : Colors.orange,
                            radius: 65,
                            titleStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          PieChartSectionData(
                            value: remaining > 0 ? remaining : 0.01,
                            title:
                                'المتبقي\n${remaining.toStringAsFixed(0)} ج.م',
                            color: Colors.teal,
                            radius: 65,
                            titleStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // الرسم بالأعمدة: استهلاك كل دورة (الخطوة 9)
              const Text(
                'استهلاك كل دورة (ك.و.س)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                  child: state.records.isEmpty
                      ? const SizedBox(
                          height: 150,
                          child: Center(
                            child: Text('أضف قراءات عداد لعرض الرسم البياني'),
                          ),
                        )
                      : _PeriodsBarChart(periods: shownPeriods),
                ),
              ),
              const SizedBox(height: 20),

              // الاستهلاك اليومي في الدورة الحالية (الخطوة 10)
              const Text(
                'الاستهلاك اليومي في الدورة الحالية',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                  child: _DailyUsageChart(distribution: daily),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// كارت "الدورة دي مقابل اللي فاتت"
class _ComparisonCard extends StatelessWidget {
  final PeriodComparison? comparison;

  const _ComparisonCard({required this.comparison});

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('d/M');
    final c = comparison;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.compare_arrows, color: Colors.teal),
                SizedBox(width: 8),
                Text(
                  'الدورة دي مقابل اللي فاتت',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (c == null)
              const Text(
                'محتاجين قراءات في الدورة الحالية وفي الدورة اللي قبلها '
                'عشان نقارن بينهم.',
                style: TextStyle(color: Colors.black54, height: 1.5),
              )
            else
              ..._buildContent(c, df),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildContent(PeriodComparison c, DateFormat df) {
    final diffKwh = c.diffKwh;
    final diffCost = c.diffCostEgp;
    final pct = c.diffPercent;

    // فرق صغير جدًا بنعتبره ثابت
    final isFlat = diffKwh.abs() < 0.05;
    final isUp = diffKwh > 0;

    final Color color = isFlat
        ? Colors.grey
        : (isUp ? Colors.red : Colors.green.shade700);
    final IconData icon = isFlat
        ? Icons.remove
        : (isUp ? Icons.arrow_upward : Icons.arrow_downward);

    final String headline;
    if (isFlat) {
      headline = 'تقريبًا نفس استهلاك الدورة اللي فاتت';
    } else {
      final word = isUp ? 'زيادة' : 'نقص';
      headline =
          '$word ${diffKwh.abs().toStringAsFixed(1)} ك.و.س '
          '(${diffCost.abs().toStringAsFixed(1)} ج.م)'
          '${pct != null ? ' • ${pct.abs().toStringAsFixed(0)}%' : ''}';
    }

    return [
      Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              headline,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Text(
        'الدورة اللي فاتت (${df.format(c.previous.start)} - ${df.format(c.previous.end)}): '
        '${c.previous.consumptionKwh.toStringAsFixed(1)} ك.و.س • '
        '${c.previous.costEgp.toStringAsFixed(1)} ج.م',
        style: const TextStyle(height: 1.5),
      ),
      const SizedBox(height: 6),
      Text(
        'توقع الدورة دي لآخرها: '
        '${c.projectedKwh.toStringAsFixed(1)} ك.و.س • '
        '${c.projectedCostEgp.toStringAsFixed(1)} ج.م',
        style: const TextStyle(height: 1.5),
      ),
      const SizedBox(height: 6),
      Text(
        'لحد دلوقتي: ${c.currentKwhSoFar.toStringAsFixed(1)} ك.و.س',
        style: const TextStyle(color: Colors.black54, height: 1.5),
      ),
      if (c.isEarlyEstimate) ...[
        const SizedBox(height: 8),
        Text(
          'التوقع لسه تقريبي لأن الدورة في أولها (${c.daysPassed} يوم بس)، '
          'وبيبقى أدق كل ما الأيام تعدي.',
          style: TextStyle(color: Colors.orange.shade800, fontSize: 12.5),
        ),
      ],
    ];
  }
}

/// Bar Chart: عمود لكل دورة (الدورة الحالية بلون مختلف)
class _PeriodsBarChart extends StatelessWidget {
  final List<PeriodTotal> periods;

  const _PeriodsBarChart({required this.periods});

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('d/M');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 230,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final idx = value.toInt();
                      if (value != idx.toDouble() ||
                          idx < 0 ||
                          idx >= periods.length) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          df.format(periods[idx].start),
                          style: const TextStyle(fontSize: 11),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < periods.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: periods[i].consumptionKwh,
                        color: periods[i].isCurrent
                            ? Colors.orange
                            : Colors.teal,
                        width: 18,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'تحت كل عمود: أول يوم في الدورة. البرتقالي = الدورة الحالية (لحد دلوقتي).',
          style: TextStyle(color: Colors.black54, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }
}

/// Bar Chart: استهلاك كل يوم في الدورة الحالية (تقديري) + أعلى فترة استهلاك
class _DailyUsageChart extends StatelessWidget {
  final DailyDistribution distribution;

  const _DailyUsageChart({required this.distribution});

  @override
  Widget build(BuildContext context) {
    final days = distribution.days;
    final hasUsage = days.any((d) => d.kwh > 0);

    if (days.isEmpty || !hasUsage) {
      return const SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'مفيش استهلاك مسجّل في الدورة الحالية لسه.\n'
            'سجّل قراءتين على الأقل عشان نوزّع الاستهلاك على الأيام.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, height: 1.5),
          ),
        ),
      );
    }

    final df = DateFormat('d/M');
    final peak = distribution.peak;

    String peakText = '';
    if (peak != null) {
      final range = peak.days <= 1
          ? 'يوم ${df.format(peak.from)}'
          : 'من ${df.format(peak.from)} إلى ${df.format(peak.to)}';
      peakText =
          'أعلى فترة استهلاك كانت $range '
          '(${peak.dailyKwh.toStringAsFixed(1)} ك.و.س في اليوم).';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 220,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) {
                      final idx = value.toInt();
                      if (value != idx.toDouble() ||
                          idx < 0 ||
                          idx >= days.length) {
                        return const SizedBox.shrink();
                      }
                      // بنعرض تاريخ كل 5 أيام وآخر يوم عشان الأرقام متتزاحمش
                      final show = idx % 5 == 0 || idx == days.length - 1;
                      if (!show) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          df.format(days[idx].date),
                          style: const TextStyle(fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < days.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: days[i].kwh,
                        color: Colors.teal,
                        width: 6,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (peakText.isNotEmpty)
          Text(
            peakText,
            style: const TextStyle(fontWeight: FontWeight.bold, height: 1.5),
          ),
        const SizedBox(height: 4),
        const Text(
          'الأرقام تقديرية: استهلاك كل قراءتين بيتوزّع بالتساوي على الأيام اللي بينهم.',
          style: TextStyle(color: Colors.black54, fontSize: 12.5, height: 1.4),
        ),
      ],
    );
  }
}