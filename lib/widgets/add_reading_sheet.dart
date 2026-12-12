import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../core/period_calculator.dart';
import '../cubit/electricity_cubit.dart';
import '../models/app_models.dart';
import '../services/notification_service.dart';
import 'spike_banner.dart';
import 'voice_and_ocr_inputs.dart';

/// بتفتح شاشة إضافة قراءة، ولما تتحفظ بتعرض نتيجة الحساب.
Future<void> showAddReadingSheet(BuildContext context) async {
  final saved = await showModalBottomSheet<MeterRecord>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _AddReadingSheet(),
  );
  if (saved == null || !context.mounted) return;
  await _showResultDialog(context, saved);
  if (!context.mounted) return;
  _showTierAlertSnack(context, saved);
}

/// SnackBar تنبيه الشريحة بعد حفظ القراءة (لو `alertTierEnabled` والشرط اتحقق)
void _showTierAlertSnack(BuildContext context, MeterRecord rec) {
  final state = context.read<ElectricityCubit>().state;
  final others = state.records.where((r) => r.id != rec.id).toList();
  final summary = PeriodCalculator.summarize(
    records: [...others, rec],
    settings: state.settings,
    now: DateTime.now(),
  );
  final alert = PeriodCalculator.tierAlert(
    summary: summary,
    settings: state.settings,
  );
  if (alert == null) return;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(alert.message),
        duration: const Duration(seconds: 6),
      ),
    );

  // إشعار فعلي على الجهاز (الخطوة 15)
  NotificationService.instance.showTierAlert(alert);
}

class _AddReadingSheet extends StatefulWidget {
  const _AddReadingSheet();

  @override
  State<_AddReadingSheet> createState() => _AddReadingSheetState();
}

class _AddReadingSheetState extends State<_AddReadingSheet> {
  final _currentCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final state = context.read<ElectricityCubit>().state;
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    final last = state.lastRecord?.date;
    final lastOnly = last == null
        ? todayOnly.subtract(const Duration(days: 365))
        : DateTime(last.year, last.month, last.day);
    // مينفعش التاريخ يكون قبل آخر قراءة (التعديل على القراءات القديمة في شاشة السجل)
    final firstDate = lastOnly.isAfter(todayOnly) ? todayOnly : lastOnly;

    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(firstDate) ? firstDate : _date,
      firstDate: firstDate,
      lastDate: todayOnly,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final cubit = context.read<ElectricityCubit>();
    final curr = double.tryParse(_currentCtrl.text.trim());
    final prev = cubit.state.lastReading;

    if (curr == null || curr < 0) {
      setState(() => _error = 'اكتب رقم صحيح للقراءة');
      return;
    }
    var isReset = false;
    if (prev != null && curr < prev) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('القراءة أقل من السابقة'),
          content: Text(
            'القراءة السابقة كانت $prev والحالية $curr.\n'
            'هل ده تصفير للعداد أو تغيير عداد؟',
            style: const TextStyle(height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لا، هصحح الرقم'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('أيوه، عداد جديد'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed != true) {
        setState(() => _error = 'صحّح الرقم (القراءة السابقة $prev)');
        return;
      }
      isReset = true;
    }

    setState(() {
      _error = null;
      _saving = true;
    });

    try {
      final note = _noteCtrl.text.trim();
      final record = await cubit.addReading(
        current: curr,
        date: _date,
        note: note.isEmpty ? null : note,
        isReset: isReset,
      );
      if (!mounted) return;
      if (record == null) {
        setState(() {
          _saving = false;
          _error = 'مقدرناش نحفظ القراءة، راجع الرقم وجرّب تاني';
        });
        return;
      }
      Navigator.pop(context, record);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'حصل خطأ أثناء الحفظ، جرّب تاني';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final prev = context.read<ElectricityCubit>().state.lastReading;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'إضافة قراءة عداد',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              prev != null
                  ? 'القراءة السابقة: $prev ك.و.س'
                  : 'دي أول قراءة، هتتسجل كنقطة بداية والحساب هيبدأ من القراءة الجاية.',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _currentCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'القراءة الحالية (ك.و.س)',
                border: const OutlineInputBorder(),
                errorText: _error,
                suffixIcon: SmartInputSuffixButtons(controller: _currentCtrl),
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
                hintText: 'مثلاً: شغلنا التكييف فترة طويلة',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('حفظ القراءة', style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// نتيجة الحساب بعد حفظ القراءة
Future<void> _showResultDialog(BuildContext context, MeterRecord rec) {
  final state = context.read<ElectricityCubit>().state;
  final others = state.records.where((r) => r.id != rec.id).toList();
  final isFirst = others.isEmpty && state.settings.startingReading == null;

  final summary = PeriodCalculator.summarize(
    records: [...others, rec],
    settings: state.settings,
    now: DateTime.now(),
  );
  final kwh = summary.consumptionKwh;
  final breakdown = ElectricityTariffCalculator.calculateDetailedBreakdown(kwh);
  final remaining = breakdown.remainingToNextTier;

  // قفزة في الاستهلاك مقارنة بالمعتاد (الخطوة 12)
  final spike = PeriodCalculator.detectSpike(
    records: [...others, rec],
    recordId: rec.id,
  );

  String tierMessage;
  if (remaining == null) {
    tierMessage = kwh > 0 ? 'أنت في أعلى شريحة.' : '';
  } else if (remaining > 0) {
    tierMessage =
        'متبقي $remaining ك.و.س قبل الانتقال إلى ${breakdown.nextTierName}.';
  } else {
    tierMessage =
        'تنبيه: أنت على الحد الأقصى لهذه الشريحة، وأي زيادة ستنقلك إلى ${breakdown.nextTierName}.';
  }

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.check_circle, color: Colors.teal),
          SizedBox(width: 8),
          Text('تم حفظ القراءة'),
        ],
      ),
      content: SingleChildScrollView(
        child: isFirst
            ? const Text(
                'اتسجلت القراءة كنقطة بداية. هنحسب استهلاكك من القراءة الجاية.',
                style: TextStyle(height: 1.5),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rec.isReset) ...[
                    const Text(
                      'اتسجلت كتصفير أو عداد جديد، فالاستهلاك محسوب من الصفر.',
                      style: TextStyle(fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    'من القراءة السابقة: ${rec.consumptionKwh.toStringAsFixed(1)} ك.و.س',
                  ),
                  const SizedBox(height: 6),
                  Text('استهلاك الدورة: ${kwh.toStringAsFixed(1)} ك.و.س'),
                  const SizedBox(height: 6),
                  Text(
                    'التكلفة التقديرية للدورة: ${breakdown.totalCostEgp.toStringAsFixed(2)} ج.م',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.deepOrange,
                    ),
                  ),
                  if (spike != null) ...[
                    const SizedBox(height: 12),
                    SpikeBanner(spike: spike, showDate: false),
                  ],
                  const Divider(height: 24),
                  Text(
                    breakdown.tierName,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.teal,
                    ),
                  ),
                  if (tierMessage.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      tierMessage,
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ],
                  if (breakdown.details.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'تفاصيل حساب الشرائح:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    ...breakdown.details.map(
                      (line) => Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(line, style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                  ],
                ],
              ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('تمام'),
        ),
      ],
    ),
  );
}