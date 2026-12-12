import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../cubit/electricity_cubit.dart';
import '../models/app_models.dart';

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
      appBar: AppBar(title: const Text('الميزانية والرسوم البيانية')),
      body: BlocBuilder<ElectricityCubit, ElectricityState>(
        builder: (context, state) {
          final budget = state.monthlyBudget;
          final spent = state.latestMonthCost;
          final remaining = (budget - spent).clamp(0.0, budget);
          final ratio = budget > 0 ? (spent / budget).clamp(0.0, 1.0) : 0.0;
          final isOverBudget = spent > budget;
          final allowedKwh = ElectricityTariffCalculator.maxKwhForBudget(
            budget,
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // الرسم الدائري Pie Chart (الميزة 4)
              const Text(
                'توزيع الميزانية (Pie Chart)',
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

              // الرسم بالأعمدة Bar Chart (الميزة 4)
              const Text(
                'مقارنة الاستهلاك بالكيلووات (Bar Chart)',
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
                      : SizedBox(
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
                                      final list = state.records.reversed
                                          .toList();
                                      if (idx < 0 || idx >= list.length) {
                                        return const SizedBox.shrink();
                                      }
                                      return Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          DateFormat(
                                            'MM/dd',
                                          ).format(list[idx].date),
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              barGroups: state.records.reversed
                                  .toList()
                                  .asMap()
                                  .entries
                                  .map(
                                    (entry) => BarChartGroupData(
                                      x: entry.key,
                                      barRods: [
                                        BarChartRodData(
                                          toY: entry.value.consumptionKwh,
                                          color: Colors.teal,
                                          width: 18,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
