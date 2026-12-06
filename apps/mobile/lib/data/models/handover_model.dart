import 'profile_model.dart';

class BookingHandover {
  static const fuelLevels = ['Empty', '1/4', '1/2', '3/4', 'Full'];

  final String id, bookingId, stage, recordedBy, recordedRole, fuelLevel;
  final int odometerKm;
  final List<String> photoUrls;
  final String conditionNotes;
  final bool acknowledgedByRenter;
  final DateTime? acknowledgedAt;
  final DateTime createdAt;

  BookingHandover.fromJson(Json json)
    : id = json['id'],
      bookingId = json['booking_id'],
      stage = json['stage'],
      recordedBy = json['recorded_by'],
      recordedRole = json['recorded_role'],
      fuelLevel = json['fuel_level'],
      odometerKm = (json['odometer_km'] as num).toInt(),
      photoUrls = List<String>.unmodifiable(json['photo_urls'] ?? const []),
      conditionNotes = (json['condition_notes'] as String?) ?? '',
      acknowledgedByRenter = (json['acknowledged_by_renter'] as bool?) ?? false,
      acknowledgedAt = DateTime.tryParse(json['acknowledged_at'] ?? ''),
      createdAt = DateTime.parse(json['created_at']);
}
