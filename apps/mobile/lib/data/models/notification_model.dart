import 'profile_model.dart';

class RenterNotification {
  final String id, title, body, icon, category;
  final String? bookingId;
  final bool read;
  final DateTime time;
  RenterNotification.fromJson(Json row)
    : id = row['id'],
      title = row['title'],
      body = row['body'],
      icon = row['icon_type'] ?? '',
      category = row['category'] ?? '',
      bookingId = row['booking_id'],
      read = row['is_read'],
      time = DateTime.parse(row['created_at']).toLocal();
}
