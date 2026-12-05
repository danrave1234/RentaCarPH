import 'package:flutter_test/flutter_test.dart';
import 'package:rentacarph_mobile/core/config/cebu_time.dart';
import 'package:rentacarph_mobile/data/models/booking_model.dart';
import 'package:rentacarph_mobile/data/models/chat_model.dart';
import 'package:rentacarph_mobile/data/models/notification_model.dart';
import 'package:rentacarph_mobile/data/models/payment_model.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/models/vehicle_model.dart';

void main() {
  test('Cebu pickup remains the same instant across device time zones', () {
    final instant = cebuInstant(2026, 12, 7, 7, 30);
    expect(instant, DateTime.utc(2026, 12, 6, 23, 30));
    final localDisplay = cebuWallClock(instant.toLocal());
    expect(
      [localDisplay.day, localDisplay.hour, localDisplay.minute],
      [7, 7, 30],
    );
  });
  final pickup = DateTime.utc(2026, 12, 7, 1);
  test('one day charges the daily rental plus one CDW', () {
    final q = RentalQuote.calculate(
      1800,
      125.50,
      pickup,
      pickup.add(const Duration(hours: 24)),
    );
    expect(q.days, 1);
    expect(q.subtotal, 1800);
    expect(q.cdw, 125.50);
    expect(q.total, 1925.50);
  });
  test('each started 24-hour period adds rental and CDW at cent precision', () {
    final q = RentalQuote.calculate(
      1234.56,
      57.33,
      pickup,
      pickup.add(const Duration(days: 2, minutes: 1)),
    );
    expect(q.days, 3);
    expect(q.subtotal, 3703.68);
    expect(q.cdw, 171.99);
    expect(q.total, 3875.67);
  });
  test('rejects a zero or reversed interval', () {
    for (final date in [pickup, pickup.subtract(const Duration(days: 1))]) {
      expect(
        () => RentalQuote.calculate(1800, 100, pickup, date),
        throwsArgumentError,
      );
    }
  });
  final vehicle = <String, dynamic>{
    'id': 'v',
    'vendor_id': 'store',
    'brand': 'Toyota',
    'model': 'Vios',
    'plate_number': 'ABC-1234',
    'category': 'Sedan',
    'transmission': 'Automatic',
    'fuel_type': 'Gasoline',
    'pickup_address': 'Cebu',
    'status': 'available',
    'seats': 5,
    'year': 2024,
    'lat': 10.31,
    'lng': 123.88,
    'daily_rate': 1800,
    'cdw_rate': 65.75,
    'images': ['https://example.com/car.jpg'],
    'vendor_name': 'Cebu rentals',
    'vendor_verified': true,
  };
  test('availability RPC and joined vehicle rows support numeric and nullable fields', () {
    final v = Vehicle.fromJson(vehicle);
    expect(v.title, 'Toyota Vios');
    expect(v.dailyRate, 1800.0);
    expect(v.cdwRate, 65.75);
    expect(v.verified, isTrue);
    final joined = {...vehicle}
      ..remove('vendor_name')
      ..remove('vendor_verified')
      ..addAll({
        'images': null,
        'vendors': {
          'business_name': 'Fleet',
          'verification_status': 'verified',
        },
      });
    final other = Vehicle.fromJson(joined);
    expect(other.images, isEmpty);
    expect(other.vendor, 'Fleet');
    expect(other.verified, isTrue);
  });
  final iso = pickup.toIso8601String();
  test(
    'booking, draft and confirmation parse separate RPC and table references',
    () {
      final b = Booking.fromJson({
        'id': 'b',
        'booking_ref': 'RCP-2026-0001',
        'status': 'confirmed',
        'pickup_at': iso,
        'return_at': iso,
        'pickup_address': 'Cebu',
        'daily_rate_snapshot': 1800,
        'total_amount': 1865.75,
        'vendor_id': 'store',
        'vehicle_id': 'v',
        'vehicles': vehicle,
      });
      expect(b.confirmed, isTrue);
      expect(b.vehicle!.plate, 'ABC-1234');
      expect(b.pickup.toUtc(), pickup);
      final refs = {
        'booking_id': b.id,
        'booking_ref': b.reference,
        'payment_ref': 'PAY-1',
      };
      expect(
        PaymentDraft.fromJson({...refs, 'total_amount': 1865.75}).amount,
        1865.75,
      );
      expect(
        Confirmation.fromJson({
          ...refs,
          'amount': 1865.75,
          'method': 'gcash',
          'conversation_id': 'chat',
        }).conversationId,
        'chat',
      );
    },
  );
  test(
    'profile, payment, chat and notification rows preserve optional values',
    () {
      final p = Profile.fromJson({
        'id': 'u',
        'full_name': 'Maria Santos',
        'email': 'maria@example.com',
        'kyc_status': 'pending',
      });
      expect(p.status, 'pending');
      expect(p.avatar, isNull);
      final payment = Payment.fromJson({
        'id': 'p',
        'booking_id': 'b',
        'payment_ref': 'PAY-1',
        'method': 'gcash',
        'status': 'pending',
        'amount': 99,
        'created_at': iso,
      });
      expect(payment.paid, isNull);
      expect(methodLabel(payment.method), 'GCash');
      final msg = ChatMessage.fromJson({
        'id': 'm',
        'sender_id': 'u',
        'body': 'Hello',
        'created_at': iso,
      });
      expect(msg.sender, 'u');
      expect(msg.body, 'Hello');
      final n = RenterNotification.fromJson({
        'id': 'n',
        'title': 'Payment Received',
        'body': 'Thank you',
        'icon_type': 'wallet',
        'is_read': false,
        'created_at': iso,
      });
      expect(n.read, isFalse);
      expect(n.bookingId, isNull);
    },
  );
}
