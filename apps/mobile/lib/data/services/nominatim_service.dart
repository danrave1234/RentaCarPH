import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class NominatimService {
  final _cache = <String, LatLng?>{};
  DateTime? _lastRequest;
  Future<LatLng?> locate(String query) async {
    final key = query.trim().toLowerCase();
    if (key.isEmpty || _cache.containsKey(key)) return _cache[key];
    final now = DateTime.now();
    if (_lastRequest != null &&
        now.difference(_lastRequest!).inMilliseconds < 1000) {
      throw const FormatException(
        'Please wait a moment before searching again.',
      );
    }
    _lastRequest = now;
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': '$query, Cebu, Philippines',
      'format': 'jsonv2',
      'countrycodes': 'ph',
      'viewbox': '123.65,10.55,124.12,10.12',
      'bounded': '1',
      'limit': '1',
    });
    final res = await http
        .get(uri, headers: {'User-Agent': 'ph.rentacar.rentacarph_mobile/1.0'})
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw const FormatException(
        'Address search is unavailable. Try again later.',
      );
    }
    final rows = jsonDecode(res.body) as List;
    return _cache[key] = rows.isEmpty
        ? null
        : LatLng(
            double.parse(rows.first['lat']),
            double.parse(rows.first['lon']),
          );
  }
}
