import 'profile_model.dart';

const paymentMethods = {
  'gcash': 'GCash',
  'maya': 'Maya',
  'qrph': 'QR Ph',
  'card': 'Credit / Debit Card',
};
String methodLabel(String value) =>
    paymentMethods[value.toLowerCase()] ?? value;

class Payment {
  final String id, bookingId, reference, method, status;
  final double amount;
  final DateTime created;
  final DateTime? paid, refundedAt;
  // The simulator refunds the full charge and records its original amount.
  bool get isRefunded => status == 'refunded';
  double get refundAmount => isRefunded ? amount : 0;
  Payment.fromJson(Json row)
    : id = row['id'],
      bookingId = row['booking_id'],
      reference = row['payment_ref'],
      method = row['method'],
      status = row['status'],
      amount = (row['amount'] as num).toDouble(),
      created = DateTime.parse(row['created_at']).toLocal(),
      paid = DateTime.tryParse(row['paid_at'] ?? '')?.toLocal(),
      refundedAt = DateTime.tryParse(row['refunded_at'] ?? '')?.toLocal();
}
