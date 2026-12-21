import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/data/models/booked_date_range.dart';
import 'package:rentacarph_mobile/data/models/booking_model.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/models/vehicle_model.dart';
import 'package:rentacarph_mobile/data/repositories/auth_repository.dart';
import 'package:rentacarph_mobile/data/repositories/booking_repository.dart';
import 'package:rentacarph_mobile/data/repositories/vehicle_repository.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/ui/features/booking/simulated_gcash_sheet.dart';
import 'package:rentacarph_mobile/ui/view_models/checkout_view_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show PostgrestException, SupabaseClient;

class _RenterService extends SupabaseService {
  _RenterService(super.client);
  @override
  String get uid => 'renter';
}

class _Vehicle extends Fake implements Vehicle {}

class _Vehicles extends Fake implements VehicleRepository {
  @override
  Future<Vehicle> detail(String id) async => _Vehicle();

  @override
  Future<List<BookedDateRange>> bookedRanges(
    String id, {
    bool allowOffline = true,
  }) async => const [];
}

class _Auth extends Fake implements AuthRepository {
  @override
  Stream<Profile> profile() => Stream.value(
    Profile.fromJson({
      'id': 'user',
      'full_name': 'Demo renter',
      'email': 'demo@example.com',
      'kyc_status': 'verified',
      'phone': '09170000000',
    }),
  );
}

class _BookingRepository extends Fake implements BookingRepository {
  final pendingDraft = Completer<PaymentDraft>();
  int draftsCreated = 0;
  @override
  Future<PaymentDraft> draft(
    String vehicle,
    DateTime pickup,
    DateTime end,
    String method,
  ) {
    draftsCreated++;
    return pendingDraft.future;
  }

  final calls = <(String, String)>[];
  @override
  Future<Confirmation> complete(String id, String method) async {
    calls.add((id, method));
    return Confirmation.fromJson({
      'booking_id': id,
      'booking_ref': 'RCP-2026-0001',
      'payment_ref': 'PAY-0001',
      'method': method,
      'amount': 1925.50,
      'conversation_id': 'room',
    });
  }
}

void main() {
  BookingRepository repositoryWith(MockClientHandler handler) {
    final db = _RenterService(
      SupabaseClient(
        'https://example.test',
        'test-key',
        httpClient: MockClient(handler),
      ),
    );
    final cache = QueryCache();
    addTearDown(db.client.dispose);
    addTearDown(cache.clear);
    return BookingRepository(db, cache);
  }

  test(
    'lost draft response resumes the matching unpaid booking in checkout',
    () async {
      final pickup = DateTime.now().add(const Duration(days: 2));
      final end = pickup.add(const Duration(days: 1));
      final requests = <String>[];
      final repo = repositoryWith((request) async {
        requests.add(request.url.path);
        if (request.method == 'POST') {
          throw http.ClientException('connection closed');
        }
        expect(request.url.queryParameters, {
          'select':
              'booking_id,payment_ref,bookings!inner(booking_ref,total_amount)',
          'renter_id': 'eq.renter',
          'status': 'eq.pending',
          'bookings.renter_id': 'eq.renter',
          'bookings.vehicle_id': 'eq.car',
          'bookings.status': 'eq.pending',
          'bookings.pickup_at': 'eq.${pickup.toUtc().toIso8601String()}',
          'bookings.return_at': 'eq.${end.toUtc().toIso8601String()}',
        });
        return http.Response(
          jsonEncode([
            {
              'booking_id': 'matching-booking',
              'payment_ref': 'PAY-1',
              'bookings': {'booking_ref': 'RCP-1', 'total_amount': 1234.50},
            },
          ]),
          200,
          request: request,
        );
      });
      final model = CheckoutViewModel(
        'car',
        _Vehicles(),
        repo,
        _Auth(),
        pickup,
        end,
      );
      addTearDown(model.dispose);
      await model.availability;
      final result = (await model.prepare())!;
      expect(result.draft.bookingId, 'matching-booking');
      expect(result.draft.reference, 'RCP-1');
      expect(result.draft.amount, 1234.50);
      expect(result.draft.paymentReference, 'PAY-1');
      expect((await model.prepare())!.draft, same(result.draft));
      expect(requests, [
        '/rest/v1/rpc/create_booking_and_payment_draft',
        '/rest/v1/payments',
      ]);
    },
  );

  test(
    'missing draft or failed reconciliation preserves the original timeout',
    () async {
      for (final status in [200, 403]) {
        final timeout = TimeoutException('response lost');
        final methods = <String>[];
        final repo = repositoryWith((request) async {
          methods.add(request.method);
          if (request.method == 'POST') throw timeout;
          return http.Response(
            status == 200 ? '[]' : '{"message":"denied"}',
            status,
            request: request,
          );
        });
        await expectLater(
          repo.draft(
            'car',
            DateTime.utc(2030),
            DateTime.utc(2030, 1, 2),
            'gcash',
          ),
          throwsA(same(timeout)),
        );
        expect(methods, ['POST', 'GET']);
      }
    },
  );

  test(
    'cancellation sends the reason and clears cached rental availability',
    () async {
      final repo = repositoryWith((request) async {
        expect(request.url.path, '/rest/v1/rpc/renter_cancel_booking');
        expect(jsonDecode(request.body), {
          'p_booking_id': 'booking',
          'p_reason': 'Picked wrong dates',
        });
        return http.Response(
          '{"status":"cancelled","refund_requested":true}',
          200,
          request: request,
        );
      });
      const keys = [
        'booking:booking',
        'bookings:renter',
        'payment:booking',
        'search:dates',
        'fleet',
      ];
      for (final key in keys) {
        repo.cache.seed(key, 'stale');
      }
      expect(await repo.cancelBooking('booking', 'Picked wrong dates'), {
        'status': 'cancelled',
        'refund_requested': true,
      });
      for (final key in keys) {
        expect(repo.cache.peek(key), isNull);
      }
    },
  );

  test('definitive KYC and conflict responses never resume a draft', () async {
    for (final issue in ['KYC_REQUIRED', 'BOOKING_CONFLICT']) {
      for (final status in [200, 400]) {
        final methods = <String>[];
        final repo = repositoryWith((request) async {
          methods.add(request.method);
          return http.Response(
            jsonEncode(
              status == 200
                  ? {'error': issue}
                  : {'message': issue, 'code': 'P0001'},
            ),
            status,
            request: request,
          );
        });
        await expectLater(
          repo.draft(
            'car',
            DateTime.utc(2030),
            DateTime.utc(2030, 1, 2),
            'gcash',
          ),
          throwsA(
            isA<PostgrestException>().having(
              (e) => e.message,
              'message',
              issue,
            ),
          ),
        );
        expect(methods, ['POST']);
      }
    }
  });
  final draft = PaymentDraft.fromJson({
    'booking_id': 'booking',
    'booking_ref': 'RCP-2026-0001',
    'payment_ref': 'PAY-0001',
    'total_amount': 1925.50,
  });
  test(
    'checkout holds its dates during submission and reuses the unpaid draft',
    () async {
      final repo = _BookingRepository();
      final pickup = DateTime.now().add(const Duration(days: 1));
      final end = pickup.add(const Duration(days: 2));
      final model = CheckoutViewModel(
        'car',
        _Vehicles(),
        repo,
        _Auth(),
        pickup,
        end,
      );
      addTearDown(model.dispose);
      await model.availability;
      final first = model.prepare();
      model.selectMethod('maya');
      model.changeDates(end, end.add(const Duration(days: 1)));
      expect(await model.prepare(), isNull);
      repo.pendingDraft.complete(draft);
      final prepared = await first;
      expect(prepared?.method, 'gcash');
      expect(model.pickup, pickup);
      model.selectMethod('maya');
      final resumed = await model.prepare();
      expect(resumed?.method, 'maya');
      expect(resumed?.draft.bookingId, prepared?.draft.bookingId);
      expect(repo.draftsCreated, 1);
    },
  );
  for (final (method, name) in [('gcash', 'GCash'), ('maya', 'Maya')]) {
    testWidgets(
      '$name cancel leaves the draft unpaid and confirmation completes it once',
      (tester) async {
        final repo = _BookingRepository();
        Confirmation? result;
        await tester.pumpWidget(
          Provider<BookingRepository>.value(
            value: repo,
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: () async {
                        result = await showModalBottomSheet<Confirmation>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) =>
                              SimulatedGCashSheet(draft, method, '09170000000'),
                        );
                      },
                      child: const Text('Checkout'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Checkout'));
        await tester.pumpAndSettle();
        expect(find.text('₱1,925.50'), findsOneWidget);
        expect(find.text('Demo QR'), findsOneWidget);
        expect(find.text('No money will be transferred'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(repo.calls, isEmpty);
        expect(result, isNull);
        await tester.tap(find.text('Checkout'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm payment'));
        await tester.pump();
        expect(find.text('Connecting to payment gateway...'), findsOneWidget);
        expect(find.text('Confirm payment'), findsNothing);
        final stages = <String>{};
        for (var elapsed = 100; elapsed <= 4500; elapsed += 100) {
          await tester.pump(const Duration(milliseconds: 100));
          for (final label in [
            'Verifying $name transfer...',
            'Confirming reservation...',
          ]) {
            if (find.text(label).evaluate().isNotEmpty) stages.add(label);
          }
          if (elapsed < 2500) expect(repo.calls, isEmpty);
        }
        expect(stages.toList(), [
          'Verifying $name transfer...',
          'Confirming reservation...',
        ]);
        expect(repo.calls, [('booking', method)]);
        await tester.pumpAndSettle();
        expect(result?.paymentReference, 'PAY-0001');
      },
    );
  }
}
