import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../cubit/electricity_cubit.dart';
import '../models/app_models.dart';
import '../widgets/add_reading_sheet.dart';
import '../widgets/voice_and_ocr_inputs.dart';

/// سجل القراءات: عرض + إضافة + تعديل + حذف
class ReadingsHistoryScreen extends StatelessWidget {
  const ReadingsHistoryScreen({super.key});

  Future<void> _confirmDelete(BuildContext context, MeterRecord rec) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف القراءة'),
        content: Text(
          'هتتحذف قراءة ${rec.currentReading} ويتعاد حساب القراءة اللي بعدها. متأكد؟',
          style: const TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<ElectricityCubit>().deleteRecord(rec.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سجل القراءات')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddReadingSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('إضافة قراءة'),
      ),
      body: BlocBuilder<ElectricityCubit, ElectricityState>(
        builder: (context, state) {
          if (state.records.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'لا توجد قراءات مسجلة بعد.\nاضغط "إضافة قراءة" لتبدأ.',
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.5),
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            children: state.records.map((rec) {
              final tier = ElectricityTariffCalculator.calculateDetailedBreakdown(
                rec.consumptionKwh,
              ).tierName;
              final dateText = DateFormat('yyyy/MM/dd').format(rec.date);
              final range = rec.isReset
                  ? 'عداد جديد: من 0 إلى ${rec.currentReading}'
                  : 'من ${rec.previousReading} إلى ${rec.currentReading}';

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: rec.isReset ? Colors.orange : Colors.teal,
                    child: Icon(
                      rec.isReset ? Icons.restart_alt : Icons.bolt,
                      color: Colors.white,
                    ),
                  ),
                  title: Text(
                    '${rec.consumptionKwh.toStringAsFixed(1)} ك.و.س  •  ${rec.costEgp.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '$tier\n$range ($dateText)'
                    '${rec.note != null ? '\nملاحظة: ${rec.note}' : ''}',
                  ),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'edit') {
                        showDialog<void>(
                          context: context,
                          builder: (_) => _EditReadingDialog(record: rec),
                        );
                      } else if (v == 'delete') {
                        _confirmDelete(context, rec);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          leading: Icon(Icons.edit, color: Colors.teal),
                          title: Text('تعديل'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(Icons.delete_outline, color: Colors.red),
                          title: Text('حذف'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

/// نافذة تعديل قراءة (القراءة، التاريخ، الملاحظة)
class _EditReadingDialog extends StatefulWidget {
  final MeterRecord record;

  const _EditReadingDialog({required this.record});

  @override
  State<_EditReadingDialog> createState() => _EditReadingDialogState();
}

class _EditReadingDialogState extends State<_EditReadingDialog> {
  late final TextEditingController _currentCtrl;
  late final TextEditingController _noteCtrl;
  late DateTime _date;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _currentCtrl = TextEditingController(
      text: widget.record.currentReading.toString(),
    );
    _noteCtrl = TextEditingController(text: widget.record.note ?? '');
    _date = widget.record.date;
  }

  @override
  void dispose() {
    _currentCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _pickDate() async {
    final asc = [...context.read<ElectricityCubit>().state.records]
      ..sort((a, b) => a.date.compareTo(b.date));
    final i = asc.indexWhere((r) => r.id == widget.record.id);
    final pred = i > 0 ? asc[i - 1] : null;
    final next = (i >= 0 && i < asc.length - 1) ? asc[i + 1] : null;

    final cur = _dateOnly(widget.record.date);
    final first = pred != null
        ? _dateOnly(pred.date)
        : cur.subtract(const Duration(days: 365));
    final last = next != null ? _dateOnly(next.date) : _dateOnly(DateTime.now());
    final lastSafe = last.isBefore(cur) ? cur : last;

    var initial = _dateOnly(_date);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(lastSafe)) initial = lastSafe;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: lastSafe,
    );
    if (picked != null) {
      // بنحافظ على وقت القراءة الأصلي عشان الترتيب
      final t = widget.record.date;
      setState(
        () => _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          t.hour,
          t.minute,
          t.second,
        ),
      );
    }
  }

  Future<void> _save() async {
    final curr = double.tryParse(_currentCtrl.text.trim());
    if (curr == null || curr < 0) {
      setState(() => _error = 'اكتب رقم صحيح للقراءة');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });

    final note = _noteCtrl.text.trim();
    final err = await context.read<ElectricityCubit>().updateRecord(
      widget.record.id,
      current: curr,
      date: _date,
      note: note.isEmpty ? null : note,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تعديل القراءة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _currentCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'القراءة (ك.و.س)',
                border: const OutlineInputBorder(),
                errorText: _error,
                errorMaxLines: 3,
                suffixIcon: SmartInputSuffixButtons(
                  controller: _currentCtrl,
                  enableOcr: false,
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today),
              label: Text('التاريخ: ${DateFormat('yyyy/MM/dd').format(_date)}'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'ملاحظة (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('حفظ'),
        ),
      ],
    );
  }
}