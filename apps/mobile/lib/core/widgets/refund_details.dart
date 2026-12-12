import 'package:material_ui/material_ui.dart';

import '../../data/models/payment_model.dart';
import 'php_format.dart';

class RefundDetails extends StatelessWidget {
  final Payment payment;
  const RefundDetails(this.payment, {super.key});

  @override
  Widget build(BuildContext context) {
    if (!payment.isRefunded) return const SizedBox.shrink();
    final time = payment.refundedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        Text('Refund amount · ${php(payment.refundAmount)}'),
        Text(
          time == null
              ? 'Refund time unavailable'
              : 'Refunded · ${dateLabel(time)} (Cebu)',
        ),
      ],
    );
  }
}
