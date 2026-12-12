import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rentacarph_mobile/core/cache/query_cache.dart';
import 'package:rentacarph_mobile/data/models/booking_model.dart';
import 'package:rentacarph_mobile/data/models/handover_model.dart';
import 'package:rentacarph_mobile/data/repositories/booking_repository.dart';
import 'package:rentacarph_mobile/data/services/supabase_service.dart';
import 'package:rentacarph_mobile/ui/features/booking/pickup_pass_and_agreement.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Db extends SupabaseService {
  _Db(super.client);
  @override
  String get uid => 'renter';
}

final _booking = Booking.fromJson({
  'id': 'booking-1',
  'booking_ref': 'RCP-42',
  'status': 'confirmed',
  'pickup_address': 'Cebu City',
  'return_address': 'Mandaue City',
  'pickup_at': '2026-12-07T01:00:00Z',
  'return_at': '2026-12-08T01:30:00Z',
  'daily_rate_snapshot': 1200,
  'rental_subtotal': 2400,
  'cdw_amount': 150,
  'service_fee': 50,
  'total_amount': 2600,
  'vendor_id': 'vendor',
  'vehicle_id': 'vehicle',
  'handover_code': 'A1B2C3D4',
});
const _vendorHandover = {
  'id': 'handover-1',
  'booking_id': 'booking-1',
  'stage': 'pickup',
  'recorded_by': 'vendor',
  'recorded_role': 'vendor',
  'fuel_level': '3/4',
  'odometer_km': 25000,
  'photo_urls': ['vendor/booking-1/pickup.jpg'],
  'condition_notes': 'Scratch on left door.',
  'acknowledged_by_renter': true,
  'acknowledged_at': '2026-12-07T01:02:00Z',
  'created_at': '2026-12-07T01:01:00Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('parses a vendor handover and optional renter acknowledgement', () {
    final row = BookingHandover.fromJson(_vendorHandover);
    expect(row.id, 'handover-1');
    expect(row.bookingId, 'booking-1');
    expect(row.stage, 'pickup');
    expect(row.recordedBy, 'vendor');
    expect(row.recordedRole, 'vendor');
    expect(row.fuelLevel, '3/4');
    expect(row.odometerKm, 25000);
    expect(row.photoUrls, ['vendor/booking-1/pickup.jpg']);
    expect(row.conditionNotes, 'Scratch on left door.');
    expect(row.acknowledgedByRenter, isTrue);
    expect(row.acknowledgedAt, DateTime.utc(2026, 12, 7, 1, 2));
    expect(row.createdAt, DateTime.utc(2026, 12, 7, 1, 1));

    final unacknowledged = BookingHandover.fromJson({
      ..._vendorHandover,
      'condition_notes': null,
      'acknowledged_by_renter': false,
      'acknowledged_at': null,
    });
    expect(unacknowledged.acknowledgedAt, isNull);
    expect(unacknowledged.conditionNotes, isEmpty);
  });

  test(
    'fetches, acknowledges, signs photos and upserts a renter walkaround',
    () async {
      final methods = <String>[];
      final uploaded = <String>[];
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        httpClient: MockClient((request) async {
          final query = request.url.queryParameters;
          final path = request.url.path;
          methods.add(request.method);
          if (path.contains('/object/sign/')) {
            expect(jsonDecode(request.body)['expiresIn'], 3600);
            return http.Response(
              '{"signedURL":"/object/sign/photo?token=test"}',
              200,
            );
          }
          if (path.startsWith('/storage/v1/object/handover-photos/')) {
            uploaded.add(path.split('/handover-photos/').last);
            expect(
              uploaded.last,
              matches(RegExp(r'^renter/booking-1/\d+_car_photo\.jpg$')),
            );
            return http.Response('{"Key":"handover-photos/photo"}', 200);
          }
          expect(path, '/rest/v1/booking_handovers');
          switch (request.method) {
            case 'GET':
              expect(query['booking_id'], 'eq.booking-1');
              expect(query['order'], startsWith('stage.asc'));
              return http.Response(
                jsonEncode([_vendorHandover]),
                200,
                request: request,
              );
            case 'PATCH':
              expect(query['id'], 'eq.handover-1');
              expect(query['booking_id'], 'eq.booking-1');
              final body = jsonDecode(request.body);
              expect(body['acknowledged_by_renter'], isTrue);
              expect(DateTime.parse(body['acknowledged_at']).isUtc, isTrue);
            case 'POST':
              expect(query['on_conflict'], 'booking_id,stage');
              expect(
                request.headers['Prefer'],
                contains('resolution=ignore-duplicates'),
              );
              expect(jsonDecode(request.body), {
                'booking_id': 'booking-1',
                'stage': 'return',
                'recorded_by': 'renter',
                'recorded_role': 'renter',
                'fuel_level': 'Full',
                'odometer_km': 25400,
                'condition_notes': 'Returned clean',
                'photo_urls': uploaded,
                'acknowledged_by_renter': false,
                'acknowledged_at': null,
              });
              return http.Response(
                '[{"id":"handover-2"}]',
                201,
                request: request,
              );
            default:
              fail('Unexpected request: ${request.method} $path');
          }
          return http.Response('', 204, request: request);
        }),
      );
      addTearDown(client.dispose);
      final repository = BookingRepository(_Db(client), QueryCache());
      final records = await repository.handovers(_booking.id);
      expect(records.single.id, 'handover-1');
      await repository.acknowledgeHandover(records.single.id, _booking.id);
      final photoPath = records.single.photoUrls.single;
      final signed = await repository.signedHandoverPhotoUrl(photoPath);
      expect(signed, contains('token=test'));
      expect(await repository.signedHandoverPhotoUrl(photoPath), signed);
      expect(await repository.signedHandoverPhotoUrl(signed), signed);
      await repository.submitHandover(
        booking: _booking,
        stage: 'return',
        fuelLevel: 'Full',
        odometerKm: 25400,
        notes: '  Returned clean  ',
        photos: [
          Attachment.fromBytes(
            name: 'car photo.jpg',
            mime: 'image/jpeg',
            bytes: Uint8List.fromList([255, 216, 255]),
          ),
        ],
      );
      expect(methods, ['GET', 'PATCH', 'POST', 'POST', 'POST']);
    },
  );

  test(
    'a stage conflict only permits updating the renter’s own record',
    () async {
      var ownerMatches = true;
      final client = SupabaseClient(
        'https://example.test',
        'test-key',
        httpClient: MockClient((request) async {
          if (request.method == 'POST') {
            return http.Response('[]', 201, request: request);
          }
          expect(request.method, 'PATCH');
          expect(
            request.url.queryParameters,
            containsPair('recorded_role', 'eq.renter'),
          );
          expect(
            request.url.queryParameters,
            containsPair('recorded_by', 'eq.renter'),
          );
          return http.Response(
            ownerMatches ? '[{"id":"handover-2"}]' : '[]',
            200,
            request: request,
          );
        }),
      );
      addTearDown(client.dispose);
      final repository = BookingRepository(_Db(client), QueryCache());
      Future<void> save() => repository.submitHandover(
        booking: _booking,
        stage: 'return',
        fuelLevel: 'Full',
        odometerKm: 25400,
        notes: '',
      );
      await save();
      ownerMatches = false;
      await expectLater(save(), throwsFormatException);
    },
  );

  test('generates a valid Cebu rental agreement PDF', () async {
    final bytes = await RentalAgreementPdfService.buildBytes(
      _booking,
      handovers: [BookingHandover.fromJson(_vendorHandover)],
    );
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
    expect(latin1.decode(bytes).trimRight(), endsWith('%%EOF'));
  });

  testWidgets('used and cancelled passes expose neither QR nor code', (
    tester,
  ) async {
    for (final status in ['ongoing', 'completed', 'cancelled', 'pending']) {
      final booking = Booking.fromJson({
        'id': 'booking-1',
        'booking_ref': 'RCP-42',
        'status': status,
        'pickup_address': 'Cebu City',
        'pickup_at': '2026-12-13T01:00:00Z',
        'return_at': '2026-12-14T01:00:00Z',
        'daily_rate_snapshot': 1200,
        'total_amount': 1200,
        'vendor_id': 'vendor',
        'vehicle_id': 'vehicle',
        'handover_code': 'A1B2C3D4',
      });
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: QrPickupPassSheet(booking))),
      );
      expect(find.byType(PickupPassQr), findsNothing);
      expect(find.text('A1B2C3D4'), findsNothing);
      expect(find.text('This pickup pass is no longer valid.'), findsOneWidget);
    }
  });

  testWidgets('QR sheet renders the pass and readable handover code', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showQrPickupPassSheet(context, _booking),
              child: const Text('Open pass'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open pass'));
    await tester.pumpAndSettle();
    final qr = find.byType(PickupPassQr);
    expect(
      tester.widget<PickupPassQr>(qr).payload,
      'RENTACARPH:booking-1:A1B2C3D4',
    );
    expect(
      find.descendant(of: qr, matching: find.byType(CustomPaint)),
      findsOneWidget,
    );
    expect(find.text('A1B2C3D4'), findsOneWidget);
    expect(find.text('Cebu pickup: Cebu City'), findsOneWidget);
  });
}
