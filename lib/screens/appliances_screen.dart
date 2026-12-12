import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/electricity_cubit.dart';
import '../models/app_models.dart';

class AppliancesScreen extends StatelessWidget {
  const AppliancesScreen({super.key});

  void _showAddApplianceDialog(BuildContext context) {
    final nameCtrl = TextEditingController();
    final powerCtrl = TextEditingController();
    final voltCtrl = TextEditingController(text: '220');
    final hoursCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة جهاز كهربائي'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'اسم الجهاز (مثلاً: تكييف، سخان)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: powerCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'القدرة الكهربائية (Watt)',
                  border: OutlineInputBorder(),
                  suffixText: 'وات',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: voltCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الجهد الكهربائي (Voltage)',
                  border: OutlineInputBorder(),
                  suffixText: 'فولت',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hoursCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'ساعات التشغيل اليومية',
                  border: OutlineInputBorder(),
                  suffixText: 'ساعة',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final power = double.tryParse(powerCtrl.text.trim());
              final volt = double.tryParse(voltCtrl.text.trim()) ?? 220;
              final hours = double.tryParse(hoursCtrl.text.trim());

              if (name.isEmpty ||
                  power == null ||
                  power <= 0 ||
                  hours == null ||
                  hours <= 0 ||
                  hours > 24) {
                return;
              }

              final item = ApplianceItem(
                id: DateTime.now().millisecondsSinceEpoch.toString(),
                name: name,
                powerWatts: power,
                voltage: volt,
                dailyHours: hours,
              );

              context.read<ElectricityCubit>().addAppliance(item);
              Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الأجهزة وخطة التوفير')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddApplianceDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('إضافة جهاز'),
      ),
      body: BlocBuilder<ElectricityCubit, ElectricityState>(
        builder: (context, state) {
          final suggestions = context
              .read<ElectricityCubit>()
              .getSmartUsageSuggestions();

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
            children: [
              // ملخص استهلاك الأجهزة
              Card(
                color: Colors.teal.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          const Text('إجمالي الاستهلاك الشهري'),
                          Text(
                            '${state.totalAppliancesMonthlyKwh.toStringAsFixed(1)} ك.و.س',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.teal,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        children: [
                          const Text('التكلفة المتوقعة'),
                          Text(
                            '${state.totalAppliancesMonthlyCost.toStringAsFixed(1)} ج.م',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.deepOrange,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // بطاقة التوصيات الذكية ضمن الميزانية
              Card(
                color: Colors.amber.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.lightbulb, color: Colors.amber),
                          SizedBox(width: 8),
                          Text(
                            'المستشار الذكي للميزانية',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...suggestions.map(
                        (tip) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(tip, style: const TextStyle(height: 1.4)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                'قائمة أجهزتك الكهربائية',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),

              if (state.appliances.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('اضغط على "إضافة جهاز" لحساب تكلفة تشغيله'),
                  ),
                )
              else
                ...state.appliances.map(
                  (app) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Colors.teal,
                        child: Icon(
                          Icons.electrical_services,
                          color: Colors.white,
                        ),
                      ),
                      title: Text(
                        app.name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${app.powerWatts.toInt()} وات • ${app.voltage.toInt()} فولت (${app.currentAmps.toStringAsFixed(1)} أمبير)\n'
                        'التشغيل: ${app.dailyHours} س/يوم  |  الاستهلاك: ${app.monthlyKwh.toStringAsFixed(1)} ك.و.س/شهر',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        onPressed: () => context
                            .read<ElectricityCubit>()
                            .deleteAppliance(app.id),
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
