import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/models/vehicle_model.dart';
import 'package:rentacarph_mobile/data/repositories/vehicle_repository.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'fixtures/vehicle.dart';

class _FleetService extends SupabaseService {
  final changes = StreamController<List<Json>>.broadcast();
  _FleetService(super.client);

  @override
  Stream<List<Json>> watchVehicles() => changes.stream;
}

void main() {
  test('booked ranges load for one car and fall back offline', () async {
    var offline = false;
    final client = SupabaseClient(
      'https://example.test',
      'test-key',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/rest/v1/rpc/get_vehicle_booked_ranges');
        expect(jsonDecode(request.body), {'p_vehicle_id': 'car'});
        if (offline) throw http.ClientException('Offline');
        return http.Response(
          '[{"pickup_at":"2026-12-10T01:00:00Z","return_at":"2026-12-12T01:00:00Z"}]',
          200,
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final repo = VehicleRepository(SupabaseService(client), QueryCache());

    final range = (await repo.bookedRanges('car')).single;
    expect(range.start, DateTime.utc(2026, 12, 10, 1));
    expect(range.end, DateTime.utc(2026, 12, 12, 1));
    offline = true;
    expect(await repo.bookedRanges('car'), isEmpty);
  });

  test(
    'vehicle detail loads the full vendor despite a cached preview',
    () async {
      final preview = Vehicle.fromJson({
        ...testVehicleRow('car'),
        'vendors': {
          'business_name': 'Cebu Rentals',
          'verification_status': 'verified',
        },
      });
      expect(preview.vendor, 'Cebu Rentals');
      expect(preview.verified, isTrue);
      expect(preview.vendorProfile.vendorId, preview.vendorId);
      expect(preview.vendorProfile.logoUrl, isNull);

      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        httpClient: MockClient((request) async {
          expect(request.url.path, '/rest/v1/vehicles');
          expect(
            request.url.queryParameters['select'],
            '*,vendors(id,business_name,business_email,business_phone,'
            'business_address,description,logo_url,verification_status,registered_at,'
            'owner:profiles!vendors_owner_user_id_fkey(full_name,avatar_url))',
          );
          return http.Response(
            jsonEncode({
              ...testVehicleRow('car'),
              'vendors': {
                'id': 'vendor',
                'business_name': 'Cebu Rentals',
                'verification_status': 'verified',
                'logo_url': 'https://example.test/logo.png',
                'owner': {'avatar_url': 'https://example.test/owner.png'},
              },
            }),
            200,
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final cache = QueryCache()..seed('vehicle:car', preview);
      final repo = VehicleRepository(SupabaseService(client), cache);
      final detail = await repo.detail('car');
      expect(detail.vendorProfile.logoUrl, 'https://example.test/logo.png');
      expect(
        detail.vendorProfile.ownerAvatarUrl,
        'https://example.test/owner.png',
      );
      expect(await repo.detail('car'), same(detail));
    },
  );

  test(
    'REST supplies the fleet before Realtime and survives live errors',
    () async {
      final firstResponse = Completer<void>();
      final row = {
        'id': 'car',
        'vendor_id': 'vendor',
        'brand': 'Toyota',
        'model': 'Vios',
        'plate_number': 'ABC123',
        'category': 'sedan',
        'transmission': 'auto',
        'fuel_type': 'gas',
        'pickup_address': 'Cebu',
        'status': 'available',
        'seats': 5,
        'year': 2025,
        'lat': 10.3,
        'lng': 123.9,
        'daily_rate': 1800,
        'cdw_rate': 100,
      };
      var requests = 0;
      final db = _FleetService(
        SupabaseClient(
          'https://example.test',
          'test-key',
          httpClient: MockClient((request) async {
            expect(request.url.path, '/rest/v1/vehicles');
            requests++;
            if (requests == 1) await firstResponse.future;
            return http.Response(
              jsonEncode([
                requests == 1 ? row : {...row, 'status': 'on_rental'},
              ]),
              200,
              request: request,
            );
          }),
        ),
      );
      final cache = QueryCache();
      final repo = VehicleRepository(db, cache);
      final subscribed = Completer<void>();
      db.changes.onListen = subscribed.complete;
      final fleet = StreamIterator(repo.watchFleet());
      addTearDown(() async {
        await fleet.cancel();
        cache.clear();
        await db.changes.close();
        await db.client.dispose();
      });

      final initial = fleet.moveNext();
      await Future<void>.delayed(Duration.zero);
      expect(requests, 1);
      expect(db.changes.hasListener, isFalse);
      firstResponse.complete();
      expect(await initial, isTrue);
      expect(fleet.current.single.status, 'available');

      await subscribed.future;
      db.changes.addError(StateError('Realtime offline'));
      await Future<void>.delayed(Duration.zero);
      expect(cache.peekStream<List<Vehicle>>('fleet:live')!.single.id, 'car');
      final refreshed = fleet.moveNext();
      db.changes.add([]);
      expect(await refreshed, isTrue);
      expect(fleet.current.single.status, 'on_rental');
      expect(requests, 2);
    },
  );
}
