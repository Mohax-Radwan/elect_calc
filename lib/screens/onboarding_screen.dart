import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/electricity_cubit.dart';
import '../widgets/voice_and_ocr_inputs.dart';

/// شاشة الإعدادات الأولية (أول مرة) وهي نفسها شاشة تعديل الإعدادات
/// لما [isEditing] = true (هتتستخدم من شاشة حسابي في الخطوة 14).
class OnboardingScreen extends StatefulWidget {
  final bool isEditing;

  const OnboardingScreen({super.key, this.isEditing = false});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late int _cycleDay;
  late bool _alertTier;
  late bool _reminder;
  late final TextEditingController _startingCtrl;
  bool _saving = false;

  /// في وضع التعديل ولسه عندك قراءات مسجّلة: قراءة البداية بتتقفل (الخطوة 14)
  late final bool _startingLocked;

  @override
  void initState() {
    super.initState();
    final cubitState = context.read<ElectricityCubit>().state;
    final s = cubitState.settings;
    _startingLocked = widget.isEditing && cubitState.records.isNotEmpty;
    _cycleDay = s.billingCycleDay;
    _alertTier = s.alertTierEnabled;
    _reminder = s.reminderEnabled;
    _startingCtrl = TextEditingController(
      text: s.startingReading != null ? s.startingReading.toString() : '',
    );
  }

  @override
  void dispose() {
    _startingCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final raw = _startingCtrl.text.trim();
    double? starting;
    if (!_startingLocked && raw.isNotEmpty) {
      starting = double.tryParse(raw);
      if (starting == null || starting < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('قراءة البداية لازم تكون رقم صحيح')),
        );
        return;
      }
    }

    final cubit = context.read<ElectricityCubit>();
    final newSettings = cubit.state.settings.copyWith(
      billingCycleDay: _cycleDay,
      // لو الحقل مقفول بنسيب قراءة البداية زي ما هي
      startingReading: _startingLocked ? null : starting,
      clearStartingReading: !_startingLocked && starting == null,
      alertTierEnabled: _alertTier,
      reminderEnabled: _reminder,
      onboardingDone: true,
    );

    setState(() => _saving = true);
    try {
      // لو مفيش نت الكتابة بتتحفظ محلياً وبتتبعت بعدين، فمش هنستنى كتير
      await cubit
          .updateSettings(newSettings)
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // الواجهة بتتحدث من الـ listener حتى لو التأكيد اتأخر
    }
    if (!mounted) return;
    setState(() => _saving = false);

    // في وضع التعديل بنرجع لورا. في أول مرة الـ AuthGate هيفتح الشاشة الرئيسية لوحده
    if (widget.isEditing) {
      Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'إعدادات الحساب' : 'إعدادات البداية'),
        automaticallyImplyLeading: widget.isEditing,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!widget.isEditing) ...[
            const Text(
              'أهلاً بيك! خلينا نظبط شوية إعدادات بسيطة عشان الحسابات تطلع صح من البداية.',
              style: TextStyle(fontSize: 15, height: 1.5),
            ),
            const SizedBox(height: 16),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'دورة الحساب',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    // ignore: deprecated_member_use
                    value: _cycleDay,
                    decoration: const InputDecoration(
                      labelText: 'الشهر بيبدأ يوم كام؟',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(
                      28,
                      (i) => DropdownMenuItem(
                        value: i + 1,
                        child: Text('يوم ${i + 1}'),
                      ),
                    ),
                    onChanged: (v) {
                      if (v != null) setState(() => _cycleDay = v);
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _startingCtrl,
                    enabled: !_startingLocked,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'قراءة العداد دلوقتي (اختياري)',
                      helperText: _startingLocked
                          ? 'مقفولة لأن عندك قراءات مسجّلة. لو عايز تغيّر نقطة البداية عدّل أول قراءة من سجل القراءات.'
                          : 'لو سبتها فاضية، أول قراءة هتسجلها هتبقى نقطة البداية',
                      helperMaxLines: 3,
                      border: const OutlineInputBorder(),
                      suffixIcon: _startingLocked
                          ? null
                          : SmartInputSuffixButtons(controller: _startingCtrl),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('نبهني قبل الشريحة الأعلى'),
                  subtitle: const Text(
                    'تنبيه لما تقرب تنتقل لشريحة أغلى',
                  ),
                  value: _alertTier,
                  onChanged: (v) => setState(() => _alertTier = v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('ذكّرني بتسجيل القراءة'),
                  subtitle: const Text('عشان الأرقام تفضل دقيقة'),
                  value: _reminder,
                  onChanged: (v) => setState(() => _reminder = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      widget.isEditing ? 'حفظ' : 'ابدأ',
                      style: const TextStyle(fontSize: 16),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}