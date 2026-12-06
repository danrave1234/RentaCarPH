import 'profile_model.dart';

class Conversation {
  final String id, name, lastMessage;
  final String? logoUrl, ownerAvatarUrl;
  Conversation.fromJson(Json row)
    : id = row['id'],
      name = row['vendors']?['business_name'] ?? 'Rental partner',
      logoUrl = row['vendors']?['logo_url'],
      ownerAvatarUrl = row['vendors']?['owner']?['avatar_url'],
      lastMessage = row['last_message_text'] ?? 'Start a conversation';
}

class ChatVendorProfile {
  final String vendorId, businessName, verificationStatus;
  final String? businessEmail, businessPhone, businessAddress, description;
  final String? logoUrl, ownerName, ownerAvatarUrl;
  final String? bookingRef, bookingStatus, vehicleTitle, plateNumber;
  final DateTime? registeredAt, pickupAt, returnAt;

  factory ChatVendorProfile.fromJson(Json row) {
    final vendor = row['vendors'] as Json?;
    if (vendor == null) {
      throw const FormatException('This vendor profile is unavailable.');
    }
    return ChatVendorProfile._(vendor, row['bookings'] as Json?);
  }

  ChatVendorProfile.fromVendorJson(Json vendor) : this._(vendor, null);

  ChatVendorProfile._(Json vendor, Json? booking)
    : vendorId = vendor['id'],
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
      bookingRef = booking?['booking_ref'],
      bookingStatus = booking?['status'],
      vehicleTitle = booking?['vehicles'] == null
          ? null
          : [
              ?booking?['vehicles']['brand'],
              ?booking?['vehicles']['model'],
            ].join(' '),
      plateNumber = booking?['vehicles']?['plate_number'],
      pickupAt = DateTime.tryParse(booking?['pickup_at'] ?? ''),
      returnAt = DateTime.tryParse(booking?['return_at'] ?? '');
}

class ChatMessage {
  final String id, sender, body;
  final DateTime time;
  ChatMessage.fromJson(Json row)
    : id = row['id'],
      sender = row['sender_id'],
      body = row['body'],
      time = DateTime.parse(row['created_at']).toLocal();
}
