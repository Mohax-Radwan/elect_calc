import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../core/period_calculator.dart';

/// ملحوظة "استهلاكك زاد عن المعتاد" (بتتعرض في الـ Home وبعد حفظ القراءة)
class SpikeBanner extends StatelessWidget {
  final SpikeInfo spike;

  /// لو true بنعرض تاريخ القراءة في النص (مفيد في الـ Home)
  final bool showDate;

  const SpikeBanner({super.key, required this.spike, this.showDate = true});

  @override
  Widget build(BuildContext context) {
    final note = spike.record.note;
    final dateText = DateFormat('d/M').format(spike.record.date);
    final prefix = showDate ? 'في قراءة $dateText، ' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'استهلاكك زاد عن المعتاد، راجع إيه اللي حصل',
                  style: TextStyle(fontWeight: FontWeight.bold, height: 1.4),
                ),
                const SizedBox(height: 4),
                Text(
                  '$prefixمتوسطك اليومي كان '
                  '${spike.dailyKwh.toStringAsFixed(1)} ك.و.س مقابل '
                  '${spike.baselineDailyKwh.toStringAsFixed(1)} ك.و.س المعتاد '
                  '(حوالي ${spike.ratio.toStringAsFixed(1)} مرة).',
                  style: const TextStyle(fontSize: 13, height: 1.5),
                ),
                if (note != null && note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'ملاحظتك على القراءة: $note',
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
