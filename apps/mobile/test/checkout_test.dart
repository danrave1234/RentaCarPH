import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:rentacarph_mobile/data/models/booking_model.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/models/vehicle_model.dart';
import 'package:rentacarph_mobile/data/repositories/auth_repository.dart';
import 'package:rentacarph_mobile/data/repositories/booking_repository.dart';
import 'package:rentacarph_mobile/data/repositories/vehicle_repository.dart';
import 'package:rentacarph_mobile/ui/features/booking/simulated_gcash_sheet.dart';
import 'package:rentacarph_mobile/ui/view_models/checkout_view_model.dart';

class _Vehicle extends Fake implements Vehicle {}

class _Vehicles extends Fake implements VehicleRepository {
  @override
  Future<Vehicle> detail(String id) async => _Vehicle();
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
  testWidgets(
    'cancel leaves the draft unpaid and simulated confirmation completes it once',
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
                            SimulatedGCashSheet(draft, 'gcash', '09170000000'),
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
      await tester.tap(find.text('Confirm simulated payment'));
      await tester.pump();
      expect(find.text('Connecting to payment gateway...'), findsOneWidget);
      expect(find.text('Confirm simulated payment'), findsNothing);
      final stages = <String>{};
      for (var elapsed = 100; elapsed <= 4500; elapsed += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        for (final label in [
          'Verifying GCash transfer...',
          'Confirming reservation...',
        ]) {
          if (find.text(label).evaluate().isNotEmpty) stages.add(label);
        }
        if (elapsed < 2500) expect(repo.calls, isEmpty);
      }
      expect(stages.toList(), [
        'Verifying GCash transfer...',
        'Confirming reservation...',
      ]);
      expect(repo.calls, [('booking', 'gcash')]);
      await tester.pumpAndSettle();
      expect(result?.paymentReference, 'PAY-0001');
    },
  );
}
