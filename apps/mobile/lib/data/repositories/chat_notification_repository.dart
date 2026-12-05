import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cache/query_cache.dart';
import '../models/chat_model.dart';
import '../models/notification_model.dart';
import '../services/supabase_service.dart';

class ChatNotificationRepository {
  final SupabaseService db;
  final QueryCache cache;
  ChatNotificationRepository(this.db, this.cache);
  Stream<List<RenterNotification>> notifications() => cache.watch(
    'notifications:${db.uid}',
    () => db
        .watch('notifications', 'user_id', db.uid)
        .map((rows) => rows.map(RenterNotification.fromJson).toList()),
  );
  Future<void> markRead(String id) async {
    await db.client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id)
        .eq('user_id', db.uid);
    cache.invalidate('notifications:${db.uid}');
  }

  Stream<List<Conversation>> conversations() => cache.watch(
    'conversations:${db.uid}',
    () => db
        .watch('conversations', 'renter_id', db.uid, order: 'last_message_at')
        .asyncMap((_) async {
          final rows = await db.client
              .from('conversations')
              .select(
                'id,last_message_text,vendors(id,business_name,logo_url,'
                'verification_status,owner:profiles!vendors_owner_user_id_fkey(avatar_url))',
              )
              .eq('renter_id', db.uid)
              .order('last_message_at', ascending: false);
          return rows.map(Conversation.fromJson).toList();
        }),
  );
  Future<ChatVendorProfile> conversationProfile(
    String conversationId,
  ) => cache.fetch('conversationProfile:${db.uid}:$conversationId', () async {
    final row = await db.client
        .from('conversations')
        .select(
          'id,booking_id,vendors(id,business_name,business_email,business_phone,'
          'business_address,description,logo_url,verification_status,registered_at,'
          'owner:profiles!vendors_owner_user_id_fkey(full_name,avatar_url)),'
          'bookings(booking_ref,status,pickup_at,return_at,vehicles(brand,model,plate_number))',
        )
        .eq('id', conversationId)
        .single();
    return ChatVendorProfile.fromJson(row);
  });

  Future<String> open(String vendor, {String? bookingId}) async {
    Future<String?> lookup() async {
      final query = db.client
          .from('conversations')
          .select('id')
          .eq('vendor_id', vendor)
          .eq('renter_id', db.uid);
      final row =
          await (bookingId == null ? query : query.eq('booking_id', bookingId))
              .order('last_message_at', ascending: false)
              .limit(1)
              .maybeSingle();
      return row?['id'];
    }

    final existing = await lookup();
    if (existing != null) return existing;
    try {
      final row = await db.client
          .from('conversations')
          .insert({
            'renter_id': db.uid,
            'vendor_id': vendor,
            'booking_id': bookingId,
          })
          .select('id')
          .single();
      cache.invalidate('conversations:${db.uid}');
      return row['id'];
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
      final concurrent = await lookup();
      if (concurrent == null) rethrow;
      return concurrent;
    }
  }

  Stream<List<ChatMessage>> messages(String room) => cache.watch(
    'messages:$room',
    () => db
        .watch('messages', 'conversation_id', room)
        .map((rows) => rows.map(ChatMessage.fromJson).toList()),
  );
  Future<void> send(String room, String text) async {
    if (text.trim().isEmpty) return;
    await db.client.from('messages').insert({
      'conversation_id': room,
      'sender_id': db.uid,
      'body': text.trim(),
    });
    cache.invalidate('messages:$room');
    cache.invalidate('conversations:${db.uid}');
  }
}
