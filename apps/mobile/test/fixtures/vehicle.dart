import 'package:rentacarph_mobile/data/models/profile_model.dart';
import 'package:rentacarph_mobile/data/models/vehicle_model.dart';

Vehicle testVehicle(String id, {bool featured = false}) =>
    Vehicle.fromJson(testVehicleRow(id, featured: featured));

Json testVehicleRow(String id, {bool featured = false}) => {
  'id': id,
  'is_featured': featured,
  'vendor_id': 'vendor',
  'brand': 'Toyota',
  'model': 'Vios $id',
  'plate_number': 'ABC-$id',
  'category': 'Sedan',
  'transmission': 'Automatic',
  'fuel_type': 'Gasoline',
  'pickup_address': 'Cebu',
  'status': 'available',
  'seats': 5,
  'year': 2025,
  'lat': 10.3,
  'lng': 123.9,
  'daily_rate': 1800,
  'cdw_rate': 100,
};
