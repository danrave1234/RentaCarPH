import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/cache/query_cache.dart';
import '../models/chat_model.dart';
import '../models/notification_model.dart';
import '../models/profile_model.dart';
import '../services/supabase_service.dart';

class ChatNotificationRepository {
  final SupabaseService db;
  final QueryCache cache;
  ChatNotificationRepository(this.db, this.cache);

  List<T> _mapUniqueRows<T>(Iterable<Json> rows, T Function(Json) fromJson) {
    final seen = <Object?>{};
    return [
      for (final row in rows)
        if (seen.add(row['id'])) fromJson(row),
    ];
  }

  Stream<List<T>> _watch<T>(
    String key,
    Future<List<T>> Function() load,
    Stream<List<T>> Function() updates,
  ) => cache.watch(key, () async* {
    yield await load();
    yield* updates().handleError((Object _) {
      // Keep the last snapshot visible while Realtime reconnects.
    });
  });

  List<RenterNotification> _notificationRows(List<Json> rows) => _mapUniqueRows(
    rows.where(
      (row) => !const {
        'message',
        'messages',
        'chat',
      }.contains(((row['category'] as String?) ?? '').toLowerCase()),
    ),
    RenterNotification.fromJson,
  );

  Stream<List<RenterNotification>> notifications() {
    final uid = db.uid;
    return _watch('notifications:$uid', () async {
      final rows = await db.client
          .from('notifications')
          .select()
          .eq('user_id', uid)
          .neq('category', 'message')
          .order('created_at', ascending: false);
      return _notificationRows(rows);
    }, () => db.watch('notifications', 'user_id', uid).map(_notificationRows));
  }

  Future<void> markRead(String id) async {
    await db.client
        .from('notifications')
        .update({'is_read': true})
        .eq('id', id)
        .eq('user_id', db.uid);
    cache.invalidate('notifications:${db.uid}');
  }

  Future<List<Conversation>> _loadConversations(
    String uid, {
    bool force = false,
  }) => cache.fetch('conversations:$uid', () async {
    final rows = await db.client
        .from('conversations')
        .select(
          'id,last_message_text,vendors(id,business_name,logo_url,'
          'verification_status,owner:profiles!vendors_owner_user_id_fkey(avatar_url)),'
          'unread:messages(id)',
        )
        .eq('renter_id', uid)
        .eq('unread.is_read', false)
        .neq('unread.sender_id', uid)
        .limit(1, referencedTable: 'unread')
        .order('last_message_at', ascending: false);
    return _mapUniqueRows(rows, Conversation.fromJson);
  }, force: force);

  Stream<List<Conversation>> conversations() {
    final uid = db.uid;
    return _watch(
      'conversations:$uid',
      () => _loadConversations(uid),
      () => db
          .watch('conversations', 'renter_id', uid, order: 'last_message_at')
          .asyncMap((_) => _loadConversations(uid, force: true)),
    );
  }

  bool get cachedHasUnreadMessages {
    final key = 'conversations:${db.uid}';
    final rows =
        cache.peekStream<List<Conversation>>(key) ??
        cache.peek<List<Conversation>>(key);
    return rows?.any((room) => room.hasUnread) ?? false;
  }

  Stream<bool> hasUnreadMessages() => conversations()
      .map((rows) => rows.any((room) => room.hasUnread))
      .transform(
        StreamTransformer<bool, bool>.fromHandlers(
          handleError: (error, stack, sink) => sink.add(false),
        ),
      )
      .distinct();

  Future<void> refreshConversations() async {
    final uid = db.uid;
    cache.invalidate('conversations:$uid');
    await _loadConversations(uid);
  }

  Future<ChatVendorProfile> conversationProfile(
    String conversationId,
  ) => cache.fetch('conversationProfile:${db.uid}:$conversationId', () async {
    final row = await db.client
        .from('conversations')
        .select(
          'id,booking_id,vendors(id,business_name,business_email,business_phone,'
          'business_address,description,logo_url,verification_status,registered_at,'
          'owner:profiles!vendors_owner_user_id_fkey(full_name,avatar_url)),'
          'bookings(id,reference_code:booking_ref,pickup_at,return_at,status,'
          'vehicles(id,brand,model,plate_number,images,daily_rate)),'
          'inquired_vehicle:vehicles!conversations_inquired_vehicle_id_fkey'
          '(id,brand,model,plate_number,images,daily_rate)',
        )
        .eq('id', conversationId)
        .single();
    return ChatVendorProfile.fromJson(row);
  });

  Future<String> open(
    String vendor, {
    String? bookingId,
    String? vehicleId,
  }) async {
    final uid = db.uid;
    final inquiry = bookingId == null ? vehicleId : null;

    Future<String> reuse(String room) async {
      if (inquiry != null) {
        try {
          await db.client
              .from('conversations')
              .update({'inquired_vehicle_id': inquiry})
              .eq('id', room)
              .eq('renter_id', uid)
              .isFilter('booking_id', null);
          cache.invalidate('conversationProfile:$uid:$room');
        } on Exception {
          // The renter can still open the conversation if the update fails.
        }
      }
      return room;
    }

    Future<String?> lookup() async {
      final query = db.client
          .from('conversations')
          .select('id')
          .eq('vendor_id', vendor)
          .eq('renter_id', uid);
      final row =
          await (bookingId == null
                  ? query.isFilter('booking_id', null)
                  : query.eq('booking_id', bookingId))
              .order('last_message_at', ascending: false)
              .limit(1)
              .maybeSingle();
      return row?['id'];
    }

    final existing = await lookup();
    if (existing != null) return reuse(existing);
    try {
      final row = await db.client
          .from('conversations')
          .insert({
            'renter_id': uid,
            'vendor_id': vendor,
            'booking_id': bookingId,
            'inquired_vehicle_id': ?inquiry,
          })
          .select('id')
          .single();
      cache.invalidate('conversations:$uid');
      return row['id'];
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow;
      final concurrent = await lookup();
      if (concurrent == null) rethrow;
      return reuse(concurrent);
    }
  }

  Stream<List<ChatMessage>> messages(String room) => _watch(
    'messages:$room',
    () async {
      final rows = await db.client
          .from('messages')
          .select()
          .eq('conversation_id', room)
          .order('created_at', ascending: false);
      return _mapUniqueRows(rows, ChatMessage.fromJson);
    },
    () => db
        .watch('messages', 'conversation_id', room)
        .map((rows) => _mapUniqueRows(rows, ChatMessage.fromJson)),
  );

  Future<void> send(String room, String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    await _sendMessage(room, db.uid, body);
  }

  Future<void> sendAttachment(
    String room,
    Attachment file, {
    String caption = '',
  }) {
    if (!const {'image/jpeg', 'image/png', 'image/webp'}.contains(file.mime)) {
      throw const FormatException('Choose a JPEG, PNG or WebP image.');
    }
    final uid = db.uid;
    final text = caption.trim();
    return db.uploadAndRecord(
      'chat-attachments',
      file,
      (path) =>
          _sendMessage(room, uid, text.isEmpty ? 'Sent a photo' : text, path),
      folder: room,
    );
  }

  Future<String> signedChatAttachmentUrl(String path) {
    final scheme = Uri.tryParse(path)?.scheme;
    if (scheme == 'http' || scheme == 'https') return Future.value(path);
    return cache.fetch(
      'chatAttachment:${db.uid}:$path',
      () => db.client.storage
          .from('chat-attachments')
          .createSignedUrl(path, 3600),
      staleTime: const Duration(minutes: 55),
    );
  }

  Future<void> markConversationRead(String room) async {
    final uid = db.uid;
    await db.client
        .from('messages')
        .update({'is_read': true})
        .eq('conversation_id', room)
        .neq('sender_id', uid)
        .eq('is_read', false);
    final key = 'conversations:$uid';
    cache.updateStream<List<Conversation>>(
      key,
      (rows) => [
        for (final conversation in rows)
          conversation.id == room
              ? conversation.copyWith(hasUnread: false)
              : conversation,
      ],
    );
    cache.invalidate(key);
  }

  Future<void> _sendMessage(
    String room,
    String uid,
    String body, [
    String? path,
  ]) async {
    final message = await db.client
        .from('messages')
        .insert({
          'conversation_id': room,
          'sender_id': uid,
          'body': body,
          'attachment_url': ?path,
        })
        .select('id,sender_id,body,created_at,attachment_url,is_read')
        .single();
    final sent = ChatMessage.fromJson(message);
    cache.updateStream<List<ChatMessage>>(
      'messages:$room',
      (rows) =>
          [sent, ...rows.where((m) => m.id != sent.id)]
            ..sort((a, b) => b.time.compareTo(a.time)),
    );
    final createdAt = message['created_at'] as String;
    try {
      await db.client
          .from('conversations')
          .update({'last_message_text': body, 'last_message_at': createdAt})
          .eq('id', room)
          .eq('renter_id', uid)
          .or('last_message_at.is.null,last_message_at.lt.$createdAt');
    } on Exception {
      // The message is committed even if the preview update is denied or offline.
    } finally {
      cache.invalidate('conversations:$uid');
    }
  }
}
