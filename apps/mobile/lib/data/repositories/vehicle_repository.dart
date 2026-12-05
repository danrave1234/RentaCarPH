import '../models/profile_model.dart';
import '../models/vehicle_model.dart';
import '../services/supabase_service.dart';

typedef SearchFilters = ({
  double? min,
  double? max,
  int? seats,
  String? transmission,
  String? fuel,
});
const SearchFilters anyFilters = (
  min: null,
  max: null,
  seats: null,
  transmission: null,
  fuel: null,
);

class VehicleRepository {
  final SupabaseService db;
  VehicleRepository(this.db);
  Future<List<Vehicle>> search(
    DateTime pickup,
    DateTime end, {
    String? category,
    String text = '',
    SearchFilters filters = anyFilters,
  }) async {
    final rows = await db.client.rpc(
      'search_available_vehicles',
      params: {
        'p_pickup_at': pickup.toUtc().toIso8601String(),
        'p_return_at': end.toUtc().toIso8601String(),
        'p_category': category,
        'p_search': text.trim().isEmpty ? null : text.trim(),
        'p_min_price': filters.min,
        'p_max_price': filters.max,
        'p_seats': filters.seats,
        'p_transmission': filters.transmission,
        'p_fuel_type': filters.fuel,
      },
    );
    return (rows as List).cast<Json>().map(Vehicle.fromJson).toList();
  }

  static const listing = '*,vendors(business_name,verification_status)';
  Future<List<Vehicle>> fleet() async {
    final rows = await db.client
        .from('vehicles')
        .select(listing)
        .inFilter('status', ['available', 'on_rental'])
        .order('brand');
    return rows.map(Vehicle.fromJson).toList();
  }

  Future<Vehicle> detail(String id) async => Vehicle.fromJson(
    await db.client.from('vehicles').select(listing).eq('id', id).single(),
  );
  Future<List<Json>> reviews(String id) => db.client
      .from('reviews')
      .select('rating,comment,created_at,profiles(full_name)')
      .eq('vehicle_id', id)
      .order('created_at', ascending: false);
}
