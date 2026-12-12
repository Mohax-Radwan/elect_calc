import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../core/period_calculator.dart';
import '../cubit/electricity_cubit.dart';
import '../models/app_models.dart';
import '../widgets/spike_banner.dart';
import '../widgets/tier_alert_banner.dart';

/// الشاشة الرئيسية: صورة سريعة عن الدورة الحالية في ثانيتين
class HomeScreen extends StatelessWidget {
  /// بتتنادى لما المستخدم يدوس "إضافة قراءة"
  final VoidCallback onAddReading;

  const HomeScreen({super.key, required this.onAddReading});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الرئيسية')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onAddReading,
        icon: const Icon(Icons.add),
        label: const Text('إضافة قراءة'),
      ),
      body: BlocBuilder<ElectricityCubit, ElectricityState>(
        builder: (context, state) {
          final summary = state.periodSummary;
          final spike = PeriodCalculator.detectLatestSpike(state.records);
          final tierAlert = PeriodCalculator.tierAlert(
            summary: summary,
            settings: state.settings,
          );
          final kwh = summary.consumptionKwh;
          final breakdown = state.periodBreakdown;
          final df = DateFormat('d/M');
          final periodEnd = DateTime(
            summary.nextStart.year,
            summary.nextStart.month,
            summary.nextStart.day - 1,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: [
              // ---------- الدورة الحالية ----------
              Row(
                children: [
                  const Icon(Icons.calendar_month, color: Colors.teal),
                  const SizedBox(width: 8),
                  Text(
                    'الدورة الحالية: ${df.format(summary.start)} - ${df.format(periodEnd)}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (summary.lastReadingDate != null) ...[
                const SizedBox(height: 4),
                Text(
                  'آخر قراءة: ${DateFormat('yyyy/MM/dd').format(summary.lastReadingDate!)}',
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
              ],
              const SizedBox(height: 12),

              // تنبيه القفزة لآخر قراءة (الخطوة 12)
              if (spike != null) ...[
                SpikeBanner(spike: spike),
                const SizedBox(height: 12),
              ],

              // تنبيه قرب الشريحة الأعلى (الخطوة 13)
              if (tierAlert != null) ...[
                TierAlertBanner(alert: tierAlert),
                const SizedBox(height: 12),
              ],

              if (!summary.hasReadings)
                Card(
                  color: Colors.teal.shade50,
                  child: const Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Icon(Icons.bolt, size: 48, color: Colors.teal),
                        SizedBox(height: 12),
                        Text(
                          'مفيش قراءات في الدورة دي لسه.\nاضغط "إضافة قراءة" عشان نبدأ نحسب استهلاكك.',
                          textAlign: TextAlign.center,
                          style: TextStyle(height: 1.5),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                // ---------- الاستهلاك والتكلفة ----------
                Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _BigStat(
                          label: 'إجمالي الاستهلاك',
                          value: '${kwh.toStringAsFixed(1)} ك.و.س',
                          color: Colors.teal,
                        ),
                        Container(
                          width: 1,
                          height: 44,
                          color: Colors.teal.shade200,
                        ),
                        _BigStat(
                          label: 'التكلفة التقديرية',
                          value: '${state.periodCost.toStringAsFixed(2)} ج.م',
                          color: Colors.deepOrange,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // ---------- الشريحة الحالية ----------
                _TierCard(kwh: kwh, breakdown: breakdown),
                const SizedBox(height: 12),

                // ---------- المتوسط والتوقع ----------
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.trending_up, color: Colors.teal),
                            SizedBox(width: 8),
                            Text(
                              'المتوسط والتوقع',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'متوسط اليوم: ${state.dailyAverageKwh.toStringAsFixed(2)} ك.و.س',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'لو كملت بنفس المعدل، آخر الدورة هتوصل لـ '
                          '${state.projectedKwh.toStringAsFixed(1)} ك.و.س '
                          '(حوالي ${state.projectedCost.toStringAsFixed(1)} ج.م)',
                          style: const TextStyle(height: 1.4),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state.projectedCost > state.monthlyBudget
                              ? 'ده أعلى من ميزانيتك (${state.monthlyBudget.toStringAsFixed(0)} ج.م) بـ ${(state.projectedCost - state.monthlyBudget).toStringAsFixed(1)} ج.م'
                              : 'ده في حدود ميزانيتك (${state.monthlyBudget.toStringAsFixed(0)} ج.م)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            height: 1.4,
                            color: state.projectedCost > state.monthlyBudget
                                ? Colors.red
                                : Colors.teal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _BigStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BigStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: const TextStyle(color: Colors.black54)),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _TierCard extends StatelessWidget {
  final double kwh;
  final TariffBreakdown breakdown;

  const _TierCard({required this.kwh, required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final remaining = breakdown.remainingToNextTier;
    final nextLimit = ElectricityTariffCalculator.nextTierLimit(kwh);
    final ratio = nextLimit != null && nextLimit > 0
        ? (kwh / nextLimit).clamp(0.0, 1.0).toDouble()
        : 1.0;

    String message;
    if (remaining == null) {
      message = kwh > 0
          ? 'أنت في أعلى شريحة.'
          : 'لسه مفيش استهلاك مسجّل.';
    } else if (remaining > 0) {
      message =
          'متبقي $remaining ك.و.س قبل الانتقال إلى ${breakdown.nextTierName}.';
    } else {
      message =
          'أنت على الحد الأقصى لهذه الشريحة، وأي زيادة ستنقلك إلى ${breakdown.nextTierName}.';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.layers, color: Colors.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    breakdown.tierName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal,
                    ),
                  ),
                ),
              ],
            ),
            if (nextLimit != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 10,
                  backgroundColor: Colors.grey.shade200,
                  color: ratio > 0.8 ? Colors.orange : Colors.teal,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(message, style: const TextStyle(height: 1.4)),
          ],
        ),
      ),
    );
  }
}