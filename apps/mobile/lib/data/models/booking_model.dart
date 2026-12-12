import 'profile_model.dart';
import 'vehicle_model.dart';

class RentalQuote {
  final int days;
  final double subtotal, cdw;
  double get total => ((subtotal + cdw) * 100).round() / 100;
  const RentalQuote._(this.days, this.subtotal, this.cdw);

  factory RentalQuote.calculate(
    num rate,
    num waiver,
    DateTime pickup,
    DateTime end,
  ) {
    if (!end.isAfter(pickup) || rate < 0 || waiver < 0) {
      throw ArgumentError(
        'Choose a return after pickup and non-negative daily rates.',
      );
    }
    final days =
        (end.difference(pickup).inMicroseconds / Duration.microsecondsPerDay)
            .ceil();
    return RentalQuote._(
      days,
      (rate * days * 100).round() / 100,
      (waiver * days * 100).round() / 100,
    );
  }
}

class Booking {
  final String id, reference, status, address, vendorId, vehicleId;
  final String handoverCode, returnAddress;
  final DateTime pickup, end;
  final double rate, total;
  final double subtotal, cdwAmount, serviceFee;
  final Vehicle? vehicle;
  Booking.fromJson(Json row)
    : id = row['id'],
      reference = row['booking_ref'],
      status = row['status'],
      pickup = DateTime.parse(row['pickup_at']).toLocal(),
      end = DateTime.parse(row['return_at']).toLocal(),
      address = row['pickup_address'],
      returnAddress =
          (row['return_address'] as String?) ?? row['pickup_address'],
      handoverCode = (row['handover_code'] as String?) ?? '',
      rate = (row['daily_rate_snapshot'] as num).toDouble(),
      total = (row['total_amount'] as num).toDouble(),
      subtotal =
          ((row['rental_subtotal'] as num?) ??
                  (row['total_amount'] as num) -
                      (row['cdw_amount'] as num? ?? 0) -
                      (row['service_fee'] as num? ?? 0))
              .toDouble(),
      cdwAmount = (row['cdw_amount'] as num? ?? 0).toDouble(),
      serviceFee = (row['service_fee'] as num? ?? 0).toDouble(),
      vendorId = row['vendor_id'],
      vehicleId = row['vehicle_id'],
      vehicle = row['vehicles'] == null
          ? null
          : Vehicle.fromJson(row['vehicles']);
  bool get pendingPayment => status == 'pending' || status == 'pending_payment';
  bool get hasPickupPass => status == 'confirmed' && handoverCode.isNotEmpty;
  bool get closed =>
      ['completed', 'cancelled', 'canceled'].contains(status.toLowerCase());
  bool get confirmed => [
    'confirmed',
    'ongoing',
    'active',
    'upcoming',
  ].contains(status.toLowerCase());
}

class PaymentDraft {
  final String bookingId, reference, paymentReference;
  final double amount;
  PaymentDraft.fromJson(Json row)
    : bookingId = row['booking_id'],
      reference = row['booking_ref'],
      paymentReference = row['payment_ref'],
      amount = (row['total_amount'] as num).toDouble();
  PaymentDraft.resume(Booking booking, this.paymentReference)
    : bookingId = booking.id,
      reference = booking.reference,
      amount = booking.total;
}

class Confirmation {
  final String bookingId, reference, paymentReference, method;
  final String? conversationId;
  final double amount;
  Confirmation.fromJson(Json row)
    : bookingId = row['booking_id'],
      reference = row['booking_ref'],
      paymentReference = row['payment_ref'],
      conversationId = row['conversation_id'],
      method = row['method'],
      amount = (row['amount'] as num).toDouble();
}
