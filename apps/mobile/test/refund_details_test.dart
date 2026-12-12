import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rentacarph_mobile/core/widgets/refund_details.dart';
import 'package:rentacarph_mobile/data/models/payment_model.dart';

void main() {
  testWidgets('Maya refund uses original amount and recorded Cebu time', (
    tester,
  ) async {
    Future<void> show(String status, String? time) async {
      final payment = Payment.fromJson({
        'id': 'test',
        'booking_id': 'booking',
        'payment_ref': 'refund',
        'method': 'maya',
        'status': status,
        'amount': 2850,
        'created_at': '2026-12-12T01:00:00Z',
        'paid_at': '2026-12-12T02:00:00Z',
        'refunded_at': time,
      });
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: RefundDetails(payment))),
      );
    }

    await show('refunded', '2026-12-12T16:05:00Z');
    expect(find.text('Refund amount · ₱2,850.00'), findsOneWidget);
    expect(
      find.text('Refunded · Dec 13, 2026 · 12:05 AM (Cebu)'),
      findsOneWidget,
    );
    await show('refunded', null);
    expect(find.text('Refund time unavailable'), findsOneWidget);
    await show('paid', null);
    expect(find.textContaining('Refund'), findsNothing);
  });
}
