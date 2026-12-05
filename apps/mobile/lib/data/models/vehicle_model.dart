import 'profile_model.dart';

const vehicleCategories = [
  'Sedan',
  'Hatchback',
  'SUV',
  'MPV',
  'Van',
  'Pickup',
  'Crossover',
  'Coupe',
  'Luxury',
  'Minibus',
  'Motorcycle',
];

class Vehicle {
  final String id,
      vendorId,
      brand,
      model,
      plate,
      category,
      transmission,
      fuel,
      address,
      status,
      description,
      vendor;
  final double dailyRate, cdwRate, lat, lng, rating;
  final int seats, year, reviewCount;
  final List<String> images;
  final bool verified, featured;
  String get title => '$brand $model';

  Vehicle.fromJson(Json row)
    : id = row['id'],
      vendorId = row['vendor_id'],
      brand = row['brand'],
      model = row['model'],
      plate = row['plate_number'],
      category = row['category'],
      transmission = row['transmission'],
      fuel = row['fuel_type'],
      address = row['pickup_address'],
      status = row['status'],
      description = row['description'] ?? '',
      seats = row['seats'],
      year = row['year'],
      lat = (row['lat'] as num).toDouble(),
      lng = (row['lng'] as num).toDouble(),
      dailyRate = (row['daily_rate'] as num).toDouble(),
      cdwRate = (row['cdw_rate'] as num).toDouble(),
      images = List<String>.from(row['images'] ?? []),
      rating = (row['rating_avg'] as num? ?? 0).toDouble(),
      reviewCount = row['review_count'] ?? 0,
      featured = row['is_featured'] ?? false,
      vendor =
          row['vendor_name'] ??
          row['vendors']?['business_name'] ??
          'Rental partner',
      verified =
          row['vendor_verified'] ??
          (row['vendors']?['verification_status'] == 'verified');
}
