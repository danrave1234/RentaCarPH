import 'dart:convert';

import '../../core/cache/query_cache.dart';
import '../models/booked_date_range.dart';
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
  final QueryCache cache;
  VehicleRepository(this.db, this.cache);

  String searchKey(
    DateTime? pickup,
    DateTime? end, {
    String? category,
    String text = '',
    SearchFilters filters = anyFilters,
  }) =>
      'search:${jsonEncode([pickup?.microsecondsSinceEpoch, end?.microsecondsSinceEpoch, category, text.trim(), filters.min, filters.max, filters.seats, filters.transmission, filters.fuel])}';

  void _seedVehicles(List<Vehicle> vehicles) {
    for (final v in vehicles) {
      cache.seed('vehicle:${v.id}', v);
    }
  }

  Future<List<Vehicle>> search(
    DateTime? pickup,
    DateTime? end, {
    String? category,
    String text = '',
    SearchFilters filters = anyFilters,
  }) => cache.fetch(
    searchKey(pickup, end, category: category, text: text, filters: filters),
    () async {
      final rows = await db.client.rpc(
        'search_available_vehicles',
        params: {
          'p_pickup_at': pickup?.toUtc().toIso8601String(),
          'p_return_at': end?.toUtc().toIso8601String(),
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
    },
    onFresh: _seedVehicles,
  );

  static const listing = '*,vendors(business_name,verification_status)';
  static const _detailListing =
      '*,vendors(id,business_name,business_email,business_phone,'
      'business_address,description,logo_url,verification_status,registered_at,'
      'owner:profiles!vendors_owner_user_id_fkey(full_name,avatar_url))';

  // Fleet and search seed previews under vehicle:$id.
  static String detailKey(String id) => 'vehicle:$id:detail';

  Future<List<Vehicle>> fleet({bool force = false}) => cache.fetch(
    'fleet',
    () async {
      final rows = await db.client
          .from('vehicles')
          .select(listing)
          .inFilter('status', ['available', 'on_rental'])
          .order('brand');
      return rows.map(Vehicle.fromJson).toList();
    },
    onFresh: _seedVehicles,
    force: force,
  );

  Stream<List<Vehicle>> watchFleet() => cache.watch('fleet:live', () async* {
    yield await fleet();
    final updates = db.watchVehicles().asyncMap((_) => fleet(force: true));
    yield* updates.handleError((Object _) {
      // Keep the last fleet visible until a live refresh succeeds.
    });
  });

  Future<Vehicle> detail(String id) => cache.fetch(
    detailKey(id),
    () async => Vehicle.fromJson(
      await db.client
          .from('vehicles')
          .select(_detailListing)
          .eq('id', id)
          .single(),
    ),
  );

  Future<List<BookedDateRange>> bookedRanges(
    String vehicleId, {
    bool allowOffline = true,
  }) async {
    try {
      final rows = await db.client
          .rpc('get_vehicle_booked_ranges', params: {'p_vehicle_id': vehicleId})
          .timeout(const Duration(seconds: 5));
      return (rows as List).cast<Json>().map((row) {
        return BookedDateRange(
          DateTime.parse(row['pickup_at'] as String),
          DateTime.parse(row['return_at'] as String),
        );
      }).toList();
    } on Exception {
      if (!allowOffline) rethrow;
      return const [];
    }
  }

  Future<List<Json>> reviews(String id) => cache.fetch(
    'reviews:$id',
    () => db.client
        .from('reviews')
        .select(
          'rating,comment,created_at,vendor_reply,vendor_replied_at,profiles(full_name)',
        )
        .eq('vehicle_id', id)
        .order('created_at', ascending: false),
  );

  final _savingFavorites = <(String, String)>{};

  String? get _favoriteUserId {
    try {
      return db.currentUserId;
    } on UnimplementedError {
      return null;
    }
  }

  Future<Set<String>> _loadFavorites(String uid) async {
    final rows = await db.client
        .from('favorite_vehicles')
        .select('vehicle_id')
        .eq('user_id', uid);
    return {for (final row in rows) row['vehicle_id'] as String};
  }

  Stream<Set<String>> watchFavoriteIds() {
    final uid = _favoriteUserId;
    if (uid == null) return Stream.value(const <String>{});
    final key = 'favorites:$uid';
    return cache.watch(key, () async* {
      try {
        yield await _loadFavorites(uid);
      } on Exception {
        yield cache.peekStream<Set<String>>(key) ?? const <String>{};
      }
    });
  }

  Future<void> toggleFavorite(String vehicleId) async {
    final uid = _favoriteUserId;
    if (uid == null || !_savingFavorites.add((uid, vehicleId))) return;
    final key = 'favorites:$uid';
    try {
      final table = db.client.from('favorite_vehicles');
      final existing = await table
          .select('vehicle_id')
          .eq('user_id', uid)
          .eq('vehicle_id', vehicleId)
          .maybeSingle();
      if (existing != null) {
        await table.delete().eq('user_id', uid).eq('vehicle_id', vehicleId);
      } else {
        await table.upsert(
          {'user_id': uid, 'vehicle_id': vehicleId},
          onConflict: 'user_id,vehicle_id',
          ignoreDuplicates: true,
        );
      }
      cache.updateStream<Set<String>>(
        key,
        (ids) => {
          ...ids.where((id) => id != vehicleId),
          if (existing == null) vehicleId,
        },
      );
    } finally {
      _savingFavorites.remove((uid, vehicleId));
      cache.invalidate(key);
    }
  }
}
