import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../cubit/electricity_cubit.dart';
import '../models/app_models.dart';
import '../widgets/voice_and_ocr_inputs.dart';

class MeterCalculatorScreen extends StatefulWidget {
  const MeterCalculatorScreen({super.key});

  @override
  State<MeterCalculatorScreen> createState() => _MeterCalculatorScreenState();
}

class _MeterCalculatorScreenState extends State<MeterCalculatorScreen> {
  final _prevController = TextEditingController();
  final _currController = TextEditingController();

  double? _calculatedKwh;
  TariffBreakdown? _breakdown;

  void _calculateAndSave() {
    final prev = double.tryParse(_prevController.text.trim());
    final curr = double.tryParse(_currController.text.trim());

    if (prev == null || curr == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال أرقام صحيحة للقراءة السابقة والحالية'),
        ),
      );
      return;
    }

    if (curr < prev) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('القراءة الحالية يجب أن تكون أكبر من أو تساوي السابقة'),
        ),
      );
      return;
    }

    final kwh = curr - prev;
    final breakdown = ElectricityTariffCalculator.calculateDetailedBreakdown(
      kwh,
    );

    setState(() {
      _calculatedKwh = kwh;
      _breakdown = breakdown;
    });

    context.read<ElectricityCubit>().addMeterRecord(prev, curr);
    FocusScope.of(context).unfocus();
  }

  @override
  void dispose() {
    _prevController.dispose();
    _currController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حساب استهلاك العداد')),
      body: BlocBuilder<ElectricityCubit, ElectricityState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                elevation: 2,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'أدخل قراءات العداد (كتابة، بالصوت، أو تصوير العداد)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _prevController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'القراءة السابقة (ك.و.س)',
                          border: const OutlineInputBorder(),
                          suffixIcon: SmartInputSuffixButtons(
                            controller: _prevController,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _currController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'القراءة الحالية (ك.و.س)',
                          border: const OutlineInputBorder(),
                          suffixIcon: SmartInputSuffixButtons(
                            controller: _currController,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _calculateAndSave,
                        icon: const Icon(Icons.calculate),
                        label: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'احسب الاستهلاك واحفظ القراءة',
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_calculatedKwh != null && _breakdown != null) ...[
                const SizedBox(height: 16),
                Card(
                  color: Colors.teal.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Column(
                              children: [
                                const Text(
                                  'كمية الاستهلاك',
                                  style: TextStyle(color: Colors.black54),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_calculatedKwh!.toStringAsFixed(1)} ك.و.س',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              width: 1,
                              height: 40,
                              color: Colors.teal.shade200,
                            ),
                            Column(
                              children: [
                                const Text(
                                  'التكلفة التقديرية',
                                  style: TextStyle(color: Colors.black54),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_breakdown!.totalCostEgp.toStringAsFixed(2)} ج.م',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.deepOrange,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        // عرض الشريحة الحالية
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.teal.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.layers,
                                    color: Colors.teal,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _breakdown!.tierName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Colors.teal,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_breakdown!.remainingToNextTier != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _breakdown!.remainingToNextTier! > 0
                                      ? 'متبقي ${_breakdown!.remainingToNextTier} ك.و.س قبل الانتقال إلى ${_breakdown!.nextTierName}.'
                                      : 'تنبيه: أنت على الحد الأقصى لهذه الشريحة، وأي زيادة ستنقلك إلى ${_breakdown!.nextTierName}.',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        // تفاصيل تقسيم الفاتورة
                        if (_breakdown!.details.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          const Text(
                            'تفاصيل حساب الشرائح:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ..._breakdown!.details.map(
                            (line) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline,
                                    size: 16,
                                    color: Colors.teal,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      line,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const Text(
                'سجل القراءات السابقة',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (state.records.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('لا توجد قراءات مسجلة بعد'),
                  ),
                )
              else
                ...state.records.map((rec) {
                  final recTier =
                      ElectricityTariffCalculator.calculateDetailedBreakdown(
                        rec.consumptionKwh,
                      ).tierName;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Colors.teal,
                        child: Icon(Icons.bolt, color: Colors.white),
                      ),
                      title: Text(
                        '${rec.consumptionKwh.toStringAsFixed(1)} ك.و.س  •  ${rec.costEgp.toStringAsFixed(2)} ج.م',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '$recTier\nمن ${rec.previousReading} إلى ${rec.currentReading} (${DateFormat('yyyy/MM/dd').format(rec.date)})',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        onPressed: () => context
                            .read<ElectricityCubit>()
                            .deleteRecord(rec.id),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
