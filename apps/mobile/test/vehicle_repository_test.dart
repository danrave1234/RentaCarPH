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

class _FleetService extends SupabaseService {
  final changes = StreamController<List<Json>>.broadcast();
  _FleetService(super.client);

  @override
  Stream<List<Json>> watchVehicles() => changes.stream;
}

void main() {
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
