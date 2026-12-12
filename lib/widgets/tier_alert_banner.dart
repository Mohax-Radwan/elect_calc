import 'package:material_ui/material_ui.dart';
import '../core/period_calculator.dart';

/// بانر أصفر: "فاضلك X ك.و.س وتدخل شريحة أعلى" (بيتعرض في الـ Home)
class TierAlertBanner extends StatelessWidget {
  final TierAlert alert;

  const TierAlertBanner({super.key, required this.alert});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade600),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.bolt, color: Colors.amber.shade800),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              alert.message,
              style: const TextStyle(fontWeight: FontWeight.bold, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}