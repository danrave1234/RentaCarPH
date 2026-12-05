import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rentacarph_mobile/data/services/google_maps_service.dart';

void main() {
  test('address search biases Cebu, filters Philippine results and caches the pickup pin', () async {
    final service = GoogleMapsService(apiKey: 'test-key');
    var requests = 0;
    await http.runWithClient(
      () async {
        expect(
          await service.locate('  Ayala Center  '),
          const LatLng(10.32, 123.90),
        );
        expect(
          await service.locate('ayala center'),
          const LatLng(10.32, 123.90),
        );
      },
      () => MockClient((request) async {
        requests++;
        expect(request.url.host, 'maps.googleapis.com');
        expect(request.url.path, '/maps/api/geocode/json');
        expect(request.url.queryParameters, {
          'address': 'Ayala Center, Cebu, Philippines',
          'components': 'country:PH',
          'bounds': '10.12,123.65|10.55,124.12',
          'key': 'test-key',
        });
        return http.Response(
          '{"status":"OK","results":[{"geometry":{"location":{"lat":14.5,"lng":121}}},{"geometry":{"location":{"lat":10.32,"lng":123.90}}}]}',
          200,
        );
      }),
    );
    expect(requests, 1);
  });

  test(
    'a denied lookup can retry and a successful empty lookup is cached',
    () async {
      final service = GoogleMapsService(apiKey: 'test-key');
      var requests = 0;
      await http.runWithClient(
        () async {
          await expectLater(
            service.locate('Cebu address'),
            throwsFormatException,
          );
          expect(await service.locate('Cebu address'), isNull);
          expect(await service.locate('Cebu address'), isNull);
        },
        () => MockClient((_) async {
          requests++;
          return http.Response(
            requests == 1
                ? '{"status":"REQUEST_DENIED"}'
                : '{"status":"ZERO_RESULTS"}',
            200,
          );
        }),
      );
      expect(requests, 2);
    },
  );
}
