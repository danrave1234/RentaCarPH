import 'dart:convert';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../../core/config/maps_config.dart';

class GoogleMapsService {
  final String apiKey;
  GoogleMapsService({this.apiKey = GoogleMapsConfig.apiKey});

  final _cache = <String, LatLng?>{};

  Future<LatLng?> locate(String query) async {
    query = query.trim();
    final key = query.toLowerCase();
    if (key.isEmpty || _cache.containsKey(key)) return _cache[key];
    if (apiKey.isEmpty) {
      throw const FormatException(
        'Cebu address search needs a Google Geocoding API key.',
      );
    }
    final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
      'address': '$query, Cebu, Philippines',
      'components': 'country:PH',
      'bounds': '10.12,123.65|10.55,124.12',
      'key': apiKey,
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw const FormatException(
        'Address search is unavailable. Try again later.',
      );
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (body['status'] == 'ZERO_RESULTS') return _cache[key] = null;
    if (body['status'] != 'OK') {
      throw const FormatException(
        'Address search is unavailable. Try again later.',
      );
    }
    // Google's bounds bias can still return an address outside the service area.
    for (final result in body['results'] as List) {
      final location = result['geometry']['location'];
      final lat = (location['lat'] as num).toDouble();
      final lng = (location['lng'] as num).toDouble();
      if (lat >= 10.12 && lat <= 10.55 && lng >= 123.65 && lng <= 124.12) {
        return _cache[key] = LatLng(lat, lng);
      }
    }
    return _cache[key] = null;
  }
}
