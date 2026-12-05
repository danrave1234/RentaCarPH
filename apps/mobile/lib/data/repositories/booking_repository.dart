import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../core/cache/query_cache.dart';
import '../models/booking_model.dart';
import '../models/payment_model.dart';
import '../models/profile_model.dart';
import '../services/supabase_service.dart';

class BookingRepository {
  final SupabaseService db;
  final QueryCache cache;
  BookingRepository(this.db, this.cache);

  void _rentalChanged(String id) {
    for (final key in [
      'booking:$id',
      'payment:$id',
      'bookings:${db.uid}',
      'payments:${db.uid}',
      'notifications:${db.uid}',
      'search:',
      'fleet',
    ]) {
      cache.invalidate(key);
    }
  }

  Future<PaymentDraft> draft(
    String vehicle,
    DateTime pickup,
    DateTime end,
    String method,
  ) async {
    final data = await db.client.rpc(
      'create_booking_and_payment_draft',
      params: {
        'p_vehicle_id': vehicle,
        'p_pickup_at': pickup.toUtc().toIso8601String(),
        'p_return_at': end.toUtc().toIso8601String(),
        'p_method': method,
        'p_notes': null,
      },
    );
    final issue = data is Map ? data['error'] ?? data['code'] : data;
    if (issue == 'KYC_REQUIRED' || issue == 'BOOKING_CONFLICT') {
      throw PostgrestException(message: issue.toString());
    }
    final draft = PaymentDraft.fromJson(data);
    _rentalChanged(draft.bookingId);
    return draft;
  }

  Future<Confirmation> complete(String id, String method) async {
    try {
      final result = Confirmation.fromJson(
        await db.client.rpc(
          'complete_simulated_payment',
          params: {'p_booking_id': id, 'p_method': method},
        ),
      );
      _rentalChanged(id);
      cache.invalidate('conversations:${db.uid}');
      return result;
    } catch (error, stack) {
      // A response can be lost after the transaction commits. Reconcile the
      // existing payment before asking the renter to retry.
      try {
        cache.invalidate('payment:$id');
        final paid = await payment(id);
        if (paid.status == 'paid') {
          _rentalChanged(id);
          final reservation = await booking(id);
          return Confirmation.fromJson({
            'booking_id': id,
            'booking_ref': reservation.reference,
            'payment_ref': paid.reference,
            'method': paid.method,
            'amount': paid.amount,
          });
        }
      } catch (_) {
        // Preserve the original completion error when the lookup also fails.
      }
      Error.throwWithStackTrace(error, stack);
    }
  }

  static const selection =
      '*,vehicles(*,vendors(business_name,verification_status))';
  Future<List<Booking>> bookings() async {
    final rows = await db.client
        .from('bookings')
        .select(selection)
        .eq('renter_id', db.uid)
        .order('pickup_at');
    return rows.map(Booking.fromJson).toList();
  }

  Stream<List<Booking>> watchBookings() => cache.watch(
    'bookings:${db.uid}',
    () => db.watch('bookings', 'renter_id', db.uid).asyncMap((_) => bookings()),
  );
  Future<Booking> booking(String id, {bool force = false}) => cache.fetch(
    'booking:$id',
    () async => Booking.fromJson(
      await db.client
          .from('bookings')
          .select(selection)
          .eq('renter_id', db.uid)
          .eq('id', id)
          .single(),
    ),
    force: force,
  );
  Stream<List<Payment>> payments() => cache.watch(
    'payments:${db.uid}',
    () => db
        .watch('payments', 'renter_id', db.uid)
        .map((rows) => rows.map(Payment.fromJson).toList()),
  );
  Future<Payment> payment(String bookingId, {bool force = false}) =>
      cache.fetch(
        'payment:$bookingId',
        () async => Payment.fromJson(
          await db.client
              .from('payments')
              .select()
              .eq('booking_id', bookingId)
              .eq('renter_id', db.uid)
              .single(),
        ),
        force: force,
      );
  Future<void> extend(Booking booking, DateTime end) async {
    final quote = RentalQuote.calculate(booking.rate, 0, booking.end, end);
    await db.client.from('booking_extensions').insert({
      'booking_id': booking.id,
      'renter_id': db.uid,
      'previous_return_at': booking.end.toUtc().toIso8601String(),
      'requested_return_at': end.toUtc().toIso8601String(),
      'extra_days': quote.days,
      'additional_amount': quote.subtotal,
    });
    cache.invalidate('bookings:${db.uid}');
  }

  Future<void> incident(
    Booking booking,
    String type,
    String title,
    String details,
    Attachment? evidence,
  ) async {
    Future<void> record(String? path) async {
      await db.client.from('incident_reports').insert({
        'booking_id': booking.id,
        'vehicle_id': booking.vehicleId,
        'vendor_id': booking.vendorId,
        'report_type': type,
        'reported_by': db.uid,
        'title': title.trim(),
        'details': details.trim(),
        'evidence_urls': [?path],
      });
    }

    if (evidence == null) {
      await record(null);
    } else {
      await db.uploadAndRecord('incident-evidence', evidence, record);
    }
    cache.invalidate('bookings:${db.uid}');
  }

  Future<void> review(Booking booking, int rating, String comment) async {
    await db.client.from('reviews').insert({
      'booking_id': booking.id,
      'vehicle_id': booking.vehicleId,
      'vendor_id': booking.vendorId,
      'renter_id': db.uid,
      'rating': rating,
      'comment': comment.trim(),
    });
    cache.invalidate('reviews:${booking.vehicleId}');
    cache.invalidate('vehicle:${booking.vehicleId}');
    cache.invalidate('search:');
    cache.invalidate('fleet');
  }

  Future<Json?> existingReview(String id) => db.client
      .from('reviews')
      .select('rating,comment')
      .eq('booking_id', id)
      .eq('renter_id', db.uid)
      .maybeSingle();
}
