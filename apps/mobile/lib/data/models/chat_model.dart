import 'profile_model.dart';

class Conversation {
  final String id, name, lastMessage;
  final String? logoUrl, ownerAvatarUrl;
  final bool hasUnread;

  const Conversation._({
    required this.id,
    required this.name,
    required this.lastMessage,
    this.logoUrl,
    this.ownerAvatarUrl,
    this.hasUnread = false,
  });

  Conversation.fromJson(Json row)
    : id = row['id'],
      name = row['vendors']?['business_name'] ?? 'Rental partner',
      logoUrl = row['vendors']?['logo_url'],
      ownerAvatarUrl = row['vendors']?['owner']?['avatar_url'],
      lastMessage = row['last_message_text'] ?? 'Start a conversation',
      hasUnread =
          ((row['unread'] as List?)?.isNotEmpty ?? false) ||
          row['has_unread'] == true;

  Conversation copyWith({bool? hasUnread}) => Conversation._(
    id: id,
    name: name,
    lastMessage: lastMessage,
    logoUrl: logoUrl,
    ownerAvatarUrl: ownerAvatarUrl,
    hasUnread: hasUnread ?? this.hasUnread,
  );
}

class ChatVehicleContext {
  final String vehicleId, title;
  final String? imageUrl, plateNumber;
  final double? dailyRate;

  const ChatVehicleContext({
    required this.vehicleId,
    required this.title,
    this.imageUrl,
    this.dailyRate,
    this.plateNumber,
  });

  ChatVehicleContext.fromJson(Json row)
    : vehicleId = row['id'],
      title = '${row['brand']} ${row['model']}',
      imageUrl = (row['images'] as List?)?.firstOrNull as String?,
      dailyRate = (row['daily_rate'] as num?)?.toDouble(),
      plateNumber = row['plate_number'];
}

class ChatVendorProfile {
  final String vendorId, businessName, verificationStatus;
  final String? businessEmail, businessPhone, businessAddress, description;
  final String? logoUrl, ownerName, ownerAvatarUrl;
  final String? bookingId, bookingRef, bookingStatus;
  final ChatVehicleContext? bookedVehicle, inquiredVehicle;
  final DateTime? registeredAt, pickupAt, returnAt;
  String? get vehicleTitle => bookedVehicle?.title;
  String? get plateNumber => bookedVehicle?.plateNumber;

  factory ChatVendorProfile.fromJson(Json row) {
    final vendor = row['vendors'] as Json?;
    if (vendor == null) {
      throw const FormatException('This vendor profile is unavailable.');
    }
    return ChatVendorProfile._(
      vendor,
      row['bookings'] as Json?,
      bookingId: row['booking_id'] as String?,
      inquiry: row['inquired_vehicle'] as Json?,
    );
  }

  ChatVendorProfile.fromVendorJson(Json vendor) : this._(vendor, null);

  ChatVendorProfile._(
    Json vendor,
    Json? booking, {
    String? bookingId,
    Json? inquiry,
  }) : vendorId = vendor['id'],
       businessName = vendor['business_name'],
       verificationStatus = vendor['verification_status'] ?? 'unverified',
       businessEmail = vendor['business_email'],
       businessPhone = vendor['business_phone'],
       businessAddress = vendor['business_address'],
       description = vendor['description'],
       logoUrl = vendor['logo_url'],
       ownerName = vendor['owner']?['full_name'],
       ownerAvatarUrl = vendor['owner']?['avatar_url'],
       registeredAt = DateTime.tryParse(vendor['registered_at'] ?? ''),
       bookingId = bookingId ?? booking?['id'],
       bookingRef = booking?['reference_code'] ?? booking?['booking_ref'],
       bookingStatus = booking?['status'],
       bookedVehicle = booking?['vehicles'] == null
           ? null
           : ChatVehicleContext.fromJson(booking!['vehicles'] as Json),
       inquiredVehicle = inquiry == null
           ? null
           : ChatVehicleContext.fromJson(inquiry),
       pickupAt = DateTime.tryParse(booking?['pickup_at'] ?? ''),
       returnAt = DateTime.tryParse(booking?['return_at'] ?? '');
}

class ChatMessage {
  final String id, sender, body;
  final String? attachmentUrl;
  final bool isRead;
  final DateTime time;
  ChatMessage.fromJson(Json row)
    : id = row['id'],
      sender = row['sender_id'],
      body = row['body'],
      attachmentUrl = row['attachment_url'],
      isRead = row['is_read'] == true,
      time = DateTime.parse(row['created_at']).toLocal();
}
